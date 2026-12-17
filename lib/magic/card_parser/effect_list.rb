# frozen_string_literal: true

module Magic
  class CardParser
    # The effects of one spell or ability, in order, rendered as Ruby.
    #
    # Rendering walks the effects up to the first *choice point* — a "you may"
    # (OptionalEffect), a choice effect (scry), or, in a triggered ability, a
    # targeted effect — and puts everything from there on into a generated
    # Choice subclass that runs once the player has chosen. The effects after
    # the choice point are rendered the same way inside that class, so choices
    # nest (a MayChoice holding a TargetChoice).
    class EffectList < Data.define(:effects)
      SENTENCE = /(?<=\.)\s+/

      MULTI_SENTENCE_SPANS = [Effects::EachPlayerMayWheelForEnergyPaid::SPAN, Effects::OpponentExilesTopThreeYouMayPlay::SPAN,
                               Effects::GainControlBecomesVampire::SPAN, Effects::OpponentExilesThreeZonesCastFree::SPAN,
                               Effects::TokenThenDamageForCreaturesIfRed::SPAN,
                               Effects::TokenThenMillDeathtouchIfBlack::SPAN,
                               Effects::ExchangeControlThenEnergyOrSacrifice::SPAN,
                               Effects::SacrificeAnyCreaturesThenSearchForCreature::SPAN,
                               Effects::SearchCreatureOntoBattlefieldIfChosenTypeBeheld::SPAN,
                               Effects::DiesExilePowerCardsPlayOneUntilNextTurn::SPAN,
                               Effects::OpponentRevealsXExileOneMayCast::SPAN,
                               Effects::ReturnTwoCreaturesDifferentPlayers::SPAN,
                               Effects::DrawThenChooseColorBecomes::SPAN].freeze
      # Clauses of one sentence, when the sentence isn't one effect as a whole
      # ("exile it, then return it" is one effect; "draw a card, then discard a card" two).
      CLAUSE = /,? then |,? and (?=you |get |lose |gain |draw|put |create |exile the top |~ endures |~ can't be blocked |up to one target [\w ]+? gets? [+-])/i
      MAY = /\A(?:then )?you may /i
      # "... becomes a 0/0 Elemental creature until end of turn. It's still a land.": a reminder that changes nothing.
      STILL_A = /\s+It's still an? [a-z]+\.\z/
      # "exile the top card of your library. You may play that card this turn." -> one sentence (ExileTopPlayThisTurn).
      EXILE_TOP_PLAY = /(exile the top card of your library)\. You may play that card this turn\./i
      # "exile the top two cards of your library, then choose one of them. You may play that card this turn." -> one
      # sentence (ExileTopChooseOnePlayThisTurn); the ", then" would otherwise split it.
      EXILE_TOP_CHOOSE_PLAY = /(exile the top \w+ cards of your library), then choose one of them\. You may play that card this turn\./i
      # "exile the top two cards of your library. Choose one of them. Until the end of your next turn, you may play that
      # card." (Strongbox Raider) -> one sentence (ExileTopChooseOnePlayThisTurn, until the end of your next turn).
      EXILE_TOP_CHOOSE_PLAY_NEXT = /(exile the top \w+ cards of your library)\. Choose one of them\. Until the end of your next turn, you may play that card\./i
      # "exile the top two cards of your library. You may play them until the end of your next turn." -> one sentence
      # (ExileTopPlayUntilNextTurn).
      # "Exile target X. You may cast that card for as long as it remains exiled, and you may spend colorless mana as
      # though it were mana of any color to cast that spell." -> one sentence (ExileTarget, castable).
      EXILE_CAST_ANY_MANA = /(\bExile [^.]*)\. You may cast that card for as long as it remains exiled, and you may spend colorless mana as though it were mana of any color to cast that spell\./
      # "Mill three cards. Then you may pay {1} and 3 life. If you do, put a card from among those cards into your hand."
      # -> "Mill three cards, then you may pay {1} and 3 life to return a card from among them to your hand." (MillThenReturn)
      MILL_PAY_RETURN = /(Mill \w+ cards?)\. Then you may pay ([^.]+?)\. If you do, put a card from among those cards into your hand\./i
      EXILE_TOP_PLAY_NEXT_ONE = /(exile the top card of your library)\. Until the end of your next turn, you may play that card\./i
      EXILE_TOP_PLAY_NEXT =/(exile the top \w+ cards of your library)\. You may play them until the end of your next turn\./i
      # "Exile the top two cards of your library. If <cond>, exile the top three cards instead. Until the end of your
      # next turn, you may play those cards." (Burning Curiosity): both exiles are playable, so each says so.
      EXILE_TOP_INSTEAD_PLAY = /(exile the top \w+ cards of your library)\. (If [^,]+, )exile the top (\w+) cards instead\. Until the end of your next turn, you may play those cards\./i
      MAY_MULTI_SENTENCE =/\Ayou may (?<rest>[^.]+\.\s.+)\z/i
      IF_YOU_DO = /\A(?:If|When) you do, /i
      IF_YOU_DONT = /\AIf you don't, /i
      WHEN_YOU_DO = /\AWhen you do, /i
      # "If a Dragon was beheld, ..." is the same check: Rules::BeholdCost's optional cost is the card's kicker_cost.
      # "If this spell's additional cost was paid, ..." too: Rules::BlightCost's optional cost is the kicker_cost.
      KICKED = /\AIf (?:(?:this spell|~) was kicked|an? [A-Z][\w-]* was beheld|(?:this spell|~)'s additional cost was paid), /i
      # What follows "If this spell was kicked, ": "<effects> instead." or "instead <effects>."
      INSTEAD = /\A(?:instead,? (?<before>.+?)|(?<after>.+?),? instead)\.?\z/i
      # "it deals 4 damage instead": the same recipients as the damage it replaces.
      SAME_RECIPIENTS = /\A(?:~|it) deals (?<amount>\d+|\w+) damage(?: to that (?:creature|permanent|player))?\z/i
      # "It deals 4 damage to that creature instead if this spell's additional cost was paid." is
      # "If this spell's additional cost was paid, it deals 4 damage to that creature instead."
      TRAILING_KICKED = /\A(?<effect>.+) instead if (?<cond>(?:this spell|~)'s additional cost was paid)\.?\z/i

      # Where effects are rendered: `this` is Ruby for the card or permanent the
      # effects belong to (and the actor of any Choice they add); a spell has its
      # target in scope, so targets aren't choice points there.
      Context = Data.define(:this, :targets_in_scope)
      INSIDE_CHOICE = Context.new(this: "actor", targets_in_scope: false)

      # ", where X is <count>" after an amount of X, or "draw cards / gain life equal to <count>".
      WHERE_X = /,? where X is (?<what>[^.]+)(?=\.|\z)/
      EQUAL_TO = /\b(?<verb>draw|gain|mill|loses?) (?<noun>cards|life) equal to (?<what>[^.]+?)(?=\.|,|\z)/i

      # "draw a card for each <count>" / "you gain 1 life for each <count>": N times the count.
      FOR_EACH = /\b(?<verb>draw|gain) (?<n>an?|\d+|\w+) (?<noun>cards?|life) for each (?<what>[^.]+?)(?=\.|,|\z)/i

      # "gain 2 life for each Gate you control" (also lose): the amount is N times the count.
      LIFE_FOR_EACH = /\b(?<verb>gain|lose|gains|loses) (?<amount>\d+|\w+) life for each (?<what>[^.]+?)(?=\.|,|\z)/i

      # "Each opponent discards a card and loses 2 life": the second verb has the first's subject, so it becomes
      # a sentence of its own with that subject spelled out.
      DISCARD_AND_LOSE = /(?<who>Each opponent|Target opponent|Target player) (?<discard>discards? (?:a|\w+) cards?) and (?<lose>loses? \w+ life)/i

      PAY_X = /\byou may pay \{X\}\./i

      # "you may have target creature get +2/+0 until end of turn" (Battle-Rattle Shaman): an optional
      # "target creature gets ..." -- a `MayChoice`, then the target.
      MAY_HAVE = /\byou may have (?<who>target [^.]+?) (?<verb>get|gain) /i

      # "Put a +1/+1 counter on each creature you control. Those creatures gain vigilance until end of turn." (Felidar
      # Retreat): "those creatures" are the creatures you control, as nothing enters in between.
      # Also "each other creature you control" / "each Bear you control", and "They gain ...".
      THOSE_CREATURES = /(?<lead>\bon each (?:(?<other>other )?creature|(?<type>(?-i:[A-Z][a-z]+))) you control)\. (?:Those creatures|They) (?<gain>gain [^.]+ until end of turn)/

      # "Exile the top three cards of your library. Choose one. You may play that card this turn." (Chandra,
      # Flameshaper) is EXILE_TOP_CHOOSE_PLAY's "..., then choose one of them. You may play that card this turn."
      EXILE_TOP_CHOOSE_ONE = /(exile the top \w+ cards of your library)\. Choose one\. (You may play that card this turn\.)/i

      # `text` as one effect (some span two sentences), else every sentence (or,
      # failing that, every clause of it) as an effect; nil unless all of them parse.
      def self.parse(text)
        text = text.gsub(THOSE_CREATURES) { "#{$~[:lead]}. #{$~[:other] ? 'Other c' : ($~[:type] ? "#{$~[:type]} c" : 'C')}reatures you control #{$~[:gain]}" }
                   .gsub(EXILE_TOP_CHOOSE_ONE, '\1, then choose one of them. \2')
        text = text.gsub(EXILE_TOP_INSTEAD_PLAY, '\1, playable until the end of your next turn. \2exile the top \3 cards of your library, playable until the end of your next turn instead.')
                   .gsub(EXILE_TOP_PLAY, '\1, playable this turn')
                   .gsub(EXILE_TOP_CHOOSE_PLAY, '\1, choose one of them, playable this turn')
                   .gsub(EXILE_TOP_CHOOSE_PLAY_NEXT, '\1, choose one of them, playable until the end of your next turn')
                   .gsub(EXILE_TOP_PLAY_NEXT, '\1, playable until the end of your next turn')
                   .gsub(EXILE_TOP_PLAY_NEXT_ONE, '\1, playable until the end of your next turn')
                   .gsub(EXILE_CAST_ANY_MANA, '\1, castable while exiled with any mana')
                   .gsub(MILL_PAY_RETURN, '\1, then you may pay \2 to return a card from among them to your hand.')
                   .gsub(MAY_HAVE) { "you may #{$~[:who]} #{$~[:verb]}s " }
        text = text.sub(STILL_A, "") if text.match?(/\bbecomes?\b.*\. It's still/)
        if (m = FOR_EACH.match(text)) && (count = Count.parse(m[:what], this: Effect::THIS))
          times = Number.parse(m[:n])
          rewritten = text.sub(FOR_EACH) { "#{m[:verb]} X #{m[:noun] == 'life' ? 'life' : 'cards'}" }
          return Number.with_x(times == 1 ? count : "#{times} * #{count}") { parse(rewritten) }
        end

        text = text.gsub(DISCARD_AND_LOSE) { "#{$~[:who]} #{$~[:discard]}. #{$~[:who]} #{$~[:lose]}" }
        # "you may pay {X}. When you do, put X counters ...": the X is what the Choice::PayX remembers as `x`.
        return Number.with_x("x") { parse(text) } if PAY_X.match?(text) && !Number.x_bound?

        # An effect that reads "where X is ..." itself (Ajani, Outland Chaperone's look-at-top) still gets the whole text
        # when the rewritten one doesn't parse.
        if (m = WHERE_X.match(text)) && (count = Count.parse(m[:what], this: Effect::THIS)) &&
           (rewritten = Number.with_x(count) { parse(text.sub(WHERE_X, "")) })
          return rewritten
        elsif (m = EQUAL_TO.match(text)) && (count = Count.parse(m[:what], this: Effect::THIS))
          rewritten = text.sub(EQUAL_TO) { m[:noun] == "cards" ? "#{m[:verb]} X cards" : "#{m[:verb]} X life" }
          # "draw cards equal to its power. If you do, discard that many cards": the same count.
          rewritten = rewritten.sub(/\bdiscard that many cards\b/i, "discard X cards") if m[:verb].downcase == "draw"
          return Number.with_x(count) { parse(rewritten) }
        elsif (m = LIFE_FOR_EACH.match(text)) && !Number.x_bound? && (count = Count.parse(m[:what], this: Effect::THIS))
          rewritten = text.sub(LIFE_FOR_EACH) { "#{m[:verb]} X life" }
          return Number.with_x("#{Number.parse(m[:amount])} * #{count}") { parse(rewritten) }
        end

        effect = Effect.parse(text) and return (new(effects: [effect]) unless effect.earlier_target?)
        # "you may <an effect that spans two sentences>" (Spinner of Souls' reveal-until).
        if (m = MAY_MULTI_SENTENCE.match(text)) && (effect = Effect.parse(m[:rest])) && !effect.earlier_target? && !effect.may_choice?
          return new(effects: [OptionalEffect.new(effect:)])
        end

        effects = []
        # Effects that span several sentences keep them together as one fragment (Malevolent Rumble's reveal).
        multi = Effects::RevealTopPickRestToGraveyard::PREFIX.match(text)
        # Effects whose `SPAN` covers several sentences anywhere in the text (Wheel of Potential's, Bloodsoaked Insight's).
        span = MULTI_SENTENCE_SPANS.lazy.filter_map { _1.match(text) }.first
        sentences = if multi
                      [multi[0], *text[multi[0].length..].strip.split(SENTENCE)]
                    elsif span
                      [*span.pre_match.strip.split(SENTENCE), span[0], *span.post_match.strip.split(SENTENCE)]
                    else
                      text.split(SENTENCE)
                    end
        sentences = sentences.map do |sentence|
          (m = TRAILING_KICKED.match(sentence)) ? "If #{m[:cond]}, #{m[:effect][0].downcase}#{m[:effect][1..]} instead." : sentence
        end
        clauses = sentences.flat_map do |sentence|
          next [sentence] if KICKED.match?(sentence)
          next [sentence] if parse_sentence(sentence.sub(IF_YOU_DO, "").sub(IF_YOU_DONT, "").sub(MAY, ""))

          # Every clause of an "If you do, ..." sentence stays conditional.
          first, *rest = sentence.split(CLAUSE)
          prefix = sentence[IF_YOU_DO] || sentence[IF_YOU_DONT]
          [first, *rest.map { "#{prefix}#{_1}" }]
        end
        may_open = false
        clauses.each do |sentence|
          # "put a +1/+1 counter on ~. When you do, you may ...": nothing optional came before, so the
          # reflexive trigger just follows on (Etched Slith).
          if WHEN_YOU_DO.match?(sentence) && effects.any? && !may_open && !effects.last.is_a?(OptionalEffect) && !(effects.last.respond_to?(:may_choice?) && effects.last.may_choice?)
            sentence = sentence.sub(WHEN_YOU_DO, "").sub(/\A./, &:upcase)
          end
          if KICKED.match?(sentence)
            rest = sentence.sub(KICKED, "")
            if (instead = INSTEAD.match(rest))
              effect = kicked_instead(instead[:before] || instead[:after], effects.last) or return
              effects[-1] = effect
            else
              effect = kicked(rest) or return
              effects << effect
            end
          elsif IF_YOU_DONT.match?(sentence)
            return unless (effects.last.is_a?(OptionalEffect) || effects.last.is_a?(Effects::PayMana)) && (effect = parse_sentence(sentence.sub(IF_YOU_DONT, "")))

            effects[-1] = if effects.last.is_a?(Effects::PayMana)
                            effects.last.with(otherwise: effects.last.otherwise + [effect])
                          else
                            effects.last.with(if_you_dont: effects.last.if_you_dont + [effect])
                          end
          elsif IF_YOU_DO.match?(sentence) && (may_open || (effects.last.respond_to?(:may_choice?) && effects.last.may_choice?) || (effects.last.respond_to?(:if_you_do_choice?) && effects.last.if_you_do_choice?))
            # "you may pay {M}. If you do, ...": the pay choice is the "may"; what follows runs once it's paid
            # (every "If you do" clause after it, however many).
            may_open = true
            effects << (parse_sentence(sentence.sub(IF_YOU_DO, "")) or return)
          elsif IF_YOU_DO.match?(sentence)
            return unless effects.last.is_a?(OptionalEffect) && (effect = parse_sentence(sentence.sub(IF_YOU_DO, "")))

            effects[-1] = effects.last.with(if_you_do: effects.last.if_you_do + [effect])
          elsif MAY.match?(sentence)
            effect = parse_sentence(sentence.sub(MAY, "")) or return
            may_open = false
            effects << (effect.respond_to?(:may_choice?) && effect.may_choice? ? effect : OptionalEffect.new(effect:, if_you_do: []))
          else
            effect = parse_sentence(sentence) or return
            may_open = false
            if effect.is_a?(ConditionalEffect) && effect.instead
              # "If <condition>, <effects> instead.": replaces the plain effect before it.
              return unless effects.last && ConditionalEffect.plain?(effects.last)

              effects[-1] = effect.replacing(effects.last)
            else
              effects << effect
            end
          end
        end
        new(effects:) if effects.any? && earlier_targets?(effects)
      end

      # "Untap it." needs an earlier effect with a target for "it" to refer to.
      def self.earlier_targets?(effects)
        leaves = new(effects:).send(:leaves, effects)
        leaves.each_with_index.all? { |effect, i| !effect.earlier_target? || leaves[...i].any?(&:target_choices) }
      end

      # The rest of an "If this spell was kicked, ..." sentence. Targets are chosen as
      # the spell is cast, before anyone knows whether it was kicked, so kicked effects
      # can't target.
      def self.kicked(text)
        list = parse(text) or return
        raise UnsupportedCard, "targeted effects after \"if this spell was kicked\" are not supported" if list.targeted?

        KickedEffect.new(effects: list.effects)
      end

      # "If this spell was kicked, <effects> instead": the effect just before `replaced` runs
      # only when the spell wasn't kicked. Like kicked effects, the replacement can't target,
      # but "it"/"that creature" refers to the replaced effect's target, and a bare "it deals
      # N damage" has that effect's recipients.
      def self.kicked_instead(text, replaced)
        return unless replaced && !replaced.is_a?(KickedEffect) && !replaced.is_a?(OptionalEffect)

        if (m = SAME_RECIPIENTS.match(text)) && replaced.is_a?(Effects::DealDamage)
          return KickedEffect.new(effects: [replaced.with(amount: Number.parse(m[:amount]))], otherwise: [replaced])
        end

        effects = text.split(SENTENCE).flat_map { |sentence| sentence.split(CLAUSE) }.map { parse_sentence(_1) or return }
        if effects.any? { _1.target_choices || _1.is_a?(OptionalEffect) || _1.choice_base }
          raise UnsupportedCard, "targeted effects after \"if this spell was kicked\" are not supported"
        end

        KickedEffect.new(effects:, otherwise: [replaced])
      end

      # One sentence, capitalised; after "you may", also with its implied "You"
      # ("you may gain 3 life").
      def self.parse_sentence(sentence)
        sentence = sentence.sub(/\AThen /i, "")
        ConditionalEffect.parse(sentence) || Effect.parse(sentence[0].upcase + sentence[1..]) || Effect.parse("You #{sentence}")
      end

      def +(other) = self.class.new(effects: effects + other.effects)

      def targeted? = leaves(effects).any?(&:target_choices)

      # Class body for an instant or sorcery (`this` = "self"), a mode ("card") or
      # an activated ability ("source"): target_choices and resolve!(target:) when
      # targeted; with several targets, multi_target? with one list of choices per
      # target and resolve!(targets:), each effect using its own targets[i]. Targets
      # are chosen on casting, so they must come before any choice point.
      #
      # `x: true` (an activated ability with {X} in its cost) makes `resolve!` take `value_for_x:` whatever the
      # effects are, since any "X" in them was parsed as `value_for_x`.
      def spell_source(this: "self", x: false)
        raise UnsupportedCard, "\"if this spell was kicked\" only works on instants and sorceries" if this == "source" && kicked?
        x_param = x || uses_x? ? ", value_for_x: 0" : ""
        optional = leaves(effects).select(&:optional_target?)
        # Abilities (a planeswalker's, an activated one's) may leave "up to one target" unchosen; a spell can't.
        # ... but "up to N target ..." (an effect with max_targets) is fine on a spell: `targeting(a, b)` takes any number.
        spell_up_to = this != "source" && optional.any? && optional.all? { _1.respond_to?(:targets_as_list?) || (_1.respond_to?(:max_targets) && (!_1.max_targets.is_a?(Integer) || _1.max_targets > 1)) }
        # "{G}{U}, {T}: Double ... on up to two target creatures ..." (Zimone): an activated ability with up to N targets
        # takes them as `targets:` and caps them with `max_targets` (`Ability#valid_targets?`).
        ability_up_to = this == "source" && optional.one? && optional.first.respond_to?(:max_targets) &&
                        optional.first.max_targets.is_a?(Integer) && optional.first.max_targets > 1
        raise UnsupportedCard, "\"up to one target\" is only supported in triggered and activated abilities" if optional.any? && this != "source" && !spell_up_to
        raise UnsupportedCard, "\"up to one target\" needs to be the only target" if optional.any? && leaves(effects).count(&:target_choices) > 1

        targeted = leaves(effects).select(&:target_choices)
        # One effect that itself takes several targets ("N damage to any target and M damage to any other target").
        single_multi = targeted.one? && targeted.first.respond_to?(:multi_target?) && targeted.first.multi_target?
        raise UnsupportedCard, "multiple targets are only supported in instants and sorceries" if single_multi && this != "self"
        choices, statements = render(effects, Context.new(this:, targets_in_scope: true))
        sections = definitions + choices
        divided = targeted.one? && targeted.first.respond_to?(:divided?) && targeted.first.divided?
        # A spell divides too (`Actions::Cast#targeting(..., distribution:)`); a mode can't yet.
        raise UnsupportedCard, "dividing among targets isn't supported in modes" if divided && this == "card"

        if divided
          sections << "def target_choices\n  #{expand(targeted.first.target_choices, this)}\nend\n"
          sections << method("resolve!(distribution:#{x_param})", statements)
        elsif single_multi
          sections << "def multi_target? = true\n"
          sections << "def distinct_targets? = true\n" if targeted.first.distinct_targets?
          sections << "def target_choices\n  #{expand(targeted.first.target_choices, this)}\nend\n"
          sections << method("resolve!(targets:#{x_param})", statements)
        elsif targeted.size > 1
          lists = targeted.map { "  #{expand(_1.target_choices, this)},\n" }.join
          sections << "def multi_target? = true\n"
          sections << "def target_choices\n  [\n#{lists.gsub(/^/, '  ')}  ]\nend\n"
          sections << method("resolve!(targets:#{x_param})", statements)
        else
          sections << "def target_choices\n  #{expand(targeted.first.target_choices, this)}\nend\n" if targeted.any?
          if targeted.one? && targeted.first.respond_to?(:x_targets?)
            # "{X}, {T}: Tap X target lands." (Effects::XTargets): `ActivateAbility#targeting` takes exactly X targets.
            raise UnsupportedCard, "X targets are only supported in activated abilities" unless this == "source" && !x_param.empty?

            sections << "def targets_equal_x? = true\n"
            sections << method("resolve!(targets:#{x_param})", statements)
          elsif ability_up_to
            sections << "def max_targets = #{optional.first.max_targets}\n"
            sections << method("resolve!(targets:#{x_param})", statements)
          elsif spell_up_to
            sections << method("resolve!(targets:#{x_param})", statements)
          elsif optional.any?
            # Only the statements acting on the target are skipped without one: "Up to one target creature you control
            # can't be blocked this turn. Draw a card, then discard a card." still loots (Kaito, Cunning Infiltrator).
            guarded = statements.map do |statement|
              next statement unless statement.match?(/\btarget\b(?!:)/)

              statement.include?("\n") ? "if target\n#{statement.gsub(/^(?=.)/, '  ')}\nend" : "#{statement} if target"
            end
            guarded = ["return unless target", *statements] if guarded.all? { _1.match?(/\btarget\b(?!:)/) }
            sections << method("resolve!(target: nil#{x_param})", guarded)
          else
            # An effect reading the spell's X ("Each player mills X cards") asks for it as a keyword
            # (`Cast#resolve!` passes it; the default keeps a direct `resolve!` call working).
            params = [("target:" if targeted.any?), ("value_for_x: 0" unless x_param.empty?)].compact
            sections << method("resolve!#{"(#{params.join(', ')})" if params.any?}", statements)
          end
        end
        sections.join("\n")
      end

      # Class body for a triggered or chapter ability, whose `entry` method runs
      # the effects. A targeted ability with no legal target does nothing, unless its
      # targets are all "up to one".
      def trigger_source(entry: "call")
        raise UnsupportedCard, "\"if this spell was kicked\" only works on instants and sorceries" if kicked?
        raise UnsupportedCard, "multiple targets are only supported in instants and sorceries" if leaves(effects).any? { _1.respond_to?(:multi_target?) && _1.multi_target? }
        targets = leaves(effects).select(&:target_choices)
        point = targets.first
        if entry == "call" && targets.size > 1 && targets.none?(&:optional_target?) &&
            effects.all? { !_1.is_a?(OptionalEffect) && !_1.is_a?(KickedEffect) && !_1.choice_base }
          pools = targets.map { expand(_1.target_choices, "actor") }
          lines = calls(effects, Context.new(this: "actor", targets_in_scope: true))
          body = [method("pools", ["[#{pools.join(', ')}]"]), method("resolve!(targets:)", lines)]
          return placed_choice_source("Magic::Choice::TargetRoles", body)
        end
        if entry == "call" && targets.one? && !point.optional_target? && !point.choice_base
          nested = nested_target_source(point)
          return nested if nested
        end
        if entry == "call" && targets.one? && effects.first.equal?(point) && !point.choice_base
          klass, _ = target_choice(point, effects.drop(1), INSIDE_CHOICE)
          args = klass.include?("event.") ? "actor: actor, event: event" : "actor: actor"
          return (definitions + [klass, method("target_choice", ["TargetChoice.new(#{args})"])]).join("\n")
        end

        targeted = targets.reject(&:optional_target?)
        choices, statements = render(effects, INSIDE_CHOICE)
        unless targeted.empty? || (targeted.one? && effects.first.equal?(targeted.first))
          checks = targeted.map do |effect|
            targets = expand(effect.target_choices, "actor")
            targets = "(#{targets})" unless targets.match?(/\A\(.*\)\z/) || targets.match?(/\A[\w.()]+\z/)
            "#{targets}.none?"
          end
          statements.unshift("return if #{checks.join(' || ')}")
        end
        (definitions + choices + [method(entry, statements)]).join("\n")
      end

      private

      def placed_choice_source(base, body)
        klass = class_source("TargetChoice", base, body)
        (definitions + [klass, method("target_choice", ["TargetChoice.new(actor: actor, event: event)"])]).join("\n")
      end

      # A decision made during resolution must not defer target selection.
      def nested_target_source(point)
        # Noninteractive instructions before the target still resolve in
        # printed order, after all targets have been announced.
        if effects.include?(point) && !effects.first.equal?(point) &&
            effects.none? { _1.is_a?(OptionalEffect) || _1.is_a?(KickedEffect) || _1.choice_base }
          lines = calls(effects, Context.new(this: "actor", targets_in_scope: true))
          body = [method("choices", [expand(point.target_choices, "actor")]), "def choice_amount = 1",
                  method("resolve!(target:)", lines)]
          return placed_choice_source("Magic::Choice::Targeted", body)
        end
        return unless effects.size.between?(1, 2)

        first = effects.first
        optional = first.is_a?(OptionalEffect) && first.effects == [point] && first.if_you_dont.empty? && effects.one?
        preceding_choice = effects.last.equal?(point) && effects.size == 2 && first.respond_to?(:choice_base) &&
          %w[Magic::Choice::Scry Magic::Choice::Surveil Magic::Choice::Discard].include?(first.choice_base) && !first.target_choices
        return unless optional || preceding_choice

        base = optional ? "Magic::Choice::May" : first.choice_base
        args = optional ? "" : ", #{expand(first.choice_args, 'actor')}"
        signature = optional ? "resolve!" : "resolve!(**args)"
        lines = optional ? [] : ["super(**args)"]
        lines << expand(point.resolve_call, "actor")
        continuation = class_source("Continuation", base, ["attr_accessor :target", method(signature, lines)])
        body = [method("choices", [expand(point.target_choices, "actor")]), "def choice_amount = 1", continuation,
          method("resolve!(target:)", ["choice = Continuation.new(actor: actor#{args})", "choice.target = target", "game.choices.add(choice)"])]
        placed_choice_source("Magic::Choice::Targeted", body)
      end

      # Effects with optional and kicked ones opened up.
      def leaves(list)
        list.flat_map do |effect|
          case effect
          when OptionalEffect then effect.all_effects
          when KickedEffect then leaves(effect.otherwise) + leaves(effect.effects).reject { effect.otherwise.any? && _1.target_choices }
          else [effect]
          end
        end
      end

      def kicked? = effects.any?(KickedEffect)

      # Also an X bound to `value_for_x` with `Number.with_x` (an activated ability's {X}: Rules::ActivatedAbility).
      def uses_x? = leaves(effects).any? { (_1.respond_to?(:uses_x?) && _1.uses_x?) || (_1.respond_to?(:resolve_call) && _1.resolve_call.to_s.include?("value_for_x")) }

      def definitions = leaves(effects).filter_map(&:definitions).uniq

      def choice_point?(effect, context)
        effect.is_a?(OptionalEffect) || effect.choice_base || (!context.targets_in_scope && effect.target_choices)
      end

      # [choice classes, statements] for `list` in `context`.
      def render(list, context)
        # An explore may leave a choice pending: what follows it would run before it finished.
        raise UnsupportedCard, "effects after an explore are not supported" if leaves(list[...-1].to_a).any? { _1.respond_to?(:last_only?) && _1.last_only? }

        index = list.index { choice_point?(_1, context) } or return statements(list, context)

        point, rest = list[index], list[(index + 1)..]
        # A scry's own target ("Target player scries X") is the spell's target, not a second one.
        if context.targets_in_scope && leaves(!point.is_a?(OptionalEffect) && point.choice_base ? rest : [point, *rest]).any?(&:target_choices)
          raise UnsupportedCard, "targeted effects after a choice are not supported in spells and activated abilities"
        end

        klass, adds = case point
                      in OptionalEffect then may_choice(point, rest, context)
                      in _ if point.choice_base then effect_choice(point, rest, context)
                      else target_choice(point, rest, context)
                      end
        before_classes, before = statements(list[...index], context)
        [before_classes + Array(klass), before + adds]
      end

      # [choice classes, statements] for effects that aren't choice points; a kicked
      # effect's statements are wrapped in a check that the kicker was paid.
      def statements(list, context)
        list.each_with_index.each_with_object([[], []]) do |(effect, index), (classes, lines)|
          next lines.concat(calls([effect], context)) unless effect.is_a?(KickedEffect)

          # Anything after a choice would run before that choice resolved.
          if leaves(effect.effects + effect.otherwise).any? { choice_point?(_1, context) } && index < list.size - 1
            raise UnsupportedCard, "effects after a choice in \"if this spell was kicked\" are not supported"
          end

          inner_classes, inner = render(effect.effects, context)

          classes.concat(inner_classes)
          kicker = context.this == "self" ? "kicker_cost" : "#{context.this}.kicker_cost"
          body = ->(statements) { statements.join("\n").lines.map { "  #{_1.chomp}\n" }.join }
          if effect.otherwise.empty?
            lines << "if #{kicker}.paid?\n#{body.(inner)}end"
          else
            other_classes, other = render(effect.otherwise, context)
            raise UnsupportedCard, "choices in both branches of \"if this spell was kicked, ... instead\" are not supported" if inner_classes.any? && other_classes.any?

            classes.concat(other_classes)
            lines << "if #{kicker}.paid?\n#{body.(inner)}else\n#{body.(other)}end"
          end
        end
      end

      # Asks first; accepted runs the optional effects, and the effects after
      # them run either way.
      def may_choice(point, rest, context)
        # 608.2c. Each branch owns its continuation. Nest the classes to
        # avoid colliding names if both branches ask the same kind of question.
        if rest.any? && (point.effects + point.if_you_dont).any? { choice_point?(_1, INSIDE_CHOICE) }
          branches = { "Accepted" => point.effects, "Declined" => point.if_you_dont }
          body = branches.flat_map do |name, branch|
            classes, lines = render(branch + rest, INSIDE_CHOICE)
            entry = name == "Accepted" ? "resolve!" : "decline!"
            [class_source(name, "Magic::Choice", classes + [method("resolve!", lines)]),
             method(entry, ["#{name}.new(actor: actor, event: event).resolve!"])]
          end
          return [class_source("MayChoice", "Magic::Choice::May", body),
                  ["game.choices.add(MayChoice.new(actor: #{context.this}))"]]
        end

        accepted_classes, accepted = render(point.effects, INSIDE_CHOICE)
        rest_classes, after = render(rest, INSIDE_CHOICE)
        # They would run before that choice resolved.
        if after.any? && point.effects.any? { choice_point?(_1, INSIDE_CHOICE) || (_1.respond_to?(:last_only?) && _1.last_only?) }
          raise UnsupportedCard, "effects after an optional effect that makes a choice are not supported"
        end

        declined_classes, declined = render(point.if_you_dont, INSIDE_CHOICE)
        methods = if after.empty? && declined.empty?
                    [method("resolve!", accepted)]
                  elsif after.empty?
                    [method("resolve!", accepted), method("decline!", declined)]
                  elsif declined.empty?
                    [method("resolve!", accepted + ["finish"]), "def decline! = finish\n", method("finish", after)]
                  else
                    [method("resolve!", accepted + ["finish"]), method("decline!", declined + ["finish"]), method("finish", after)]
                  end
        [class_source("MayChoice", "Magic::Choice::May", accepted_classes + declined_classes + rest_classes + methods),
         ["game.choices.add(MayChoice.new(actor: #{context.this}))"]]
      end

      # A scry: its own Choice class, subclassed when effects follow it.
      def effect_choice(point, rest, context)
        # Later effects on the spell's target ("that much damage to that permanent") read it from the choice.
        passes_target = context.targets_in_scope && rest.any?(&:earlier_target?)
        args = expand(["actor: #{context.this}", *point.choice_args, ("target: target" if passes_target)].compact.join(", "), context.this)
        # An effect whose choice can be impossible (blight with no creature) has a choice_guard.
        guard = point.respond_to?(:choice_guard) ? " if #{expand(point.choice_guard, context.this)}" : ""
        # Something done before the choice is asked (gaining the energy that is then paid).
        prelude = point.respond_to?(:choice_prelude) ? [expand(point.choice_prelude, context.this)] : []
        return declinable_choice(point, rest, args, guard, context) if point.respond_to?(:otherwise) && point.otherwise.any?
        return [nil, [*prelude, "game.choices.add(#{point.choice_base}.new(#{args}))#{guard}"]] if rest.empty?

        classes, after = render(rest, INSIDE_CHOICE)
        methods = [method("resolve!(**args)", ["super(**args)", *after])]
        # A search the player declines (finding nothing) still runs what follows ("... then shuffle. An opponent gains
        # control of ~.", Wishclaw Talisman).
        methods << method("decline!", ["super", *after]) if point.respond_to?(:rest_on_decline?) && point.rest_on_decline?
        [class_source(point.choice_class_name, point.choice_base, classes + methods),
         [*prelude, "game.choices.add(#{point.choice_class_name}.new(#{args}))#{guard}"]]
      end

      # "You may pay {2}. If you don't, blight 2.": declining the choice, or being unable to pay, runs the
      # "If you don't" effects; the rest follows either way.
      def declinable_choice(point, rest, args, guard, context)
        rest_classes, after = render(rest, INSIDE_CHOICE)
        other_classes, otherwise = render(point.otherwise, INSIDE_CHOICE)
        body = [*other_classes, *rest_classes, method("resolve!(**args)", ["super(**args)", *after]),
                method("decline!", [*otherwise, *after])]
        add = "game.choices.add(#{point.choice_class_name}.new(#{args}))"
        [class_source(point.choice_class_name, point.choice_base, body),
         ["if #{guard.delete_prefix(' if ')}", "  #{add}", "else", *(otherwise + after).map { "  #{_1}" }, "end"]]
      end

      # A target chosen on resolution (triggered abilities). A second target's
      # choice nests inside the first's, as TargetChoice2.
      def target_choice(point, rest, context)
        index = leaves(effects).select(&:target_choices).index { _1.equal?(point) }
        name = index.to_i.zero? ? "TargetChoice" : "TargetChoice#{index + 1}"
        classes, after = render(rest, INSIDE_CHOICE)
        return optional_target_choice(name, point, classes, after, context) if point.optional_target?

        body = [method("choices", [expand(point.target_choices, "actor")]), "def choice_amount = 1\n", *classes,
                method("resolve!(target:)", [expand(point.resolve_call, "actor"), *after])]
        [class_source(name, "Magic::Choice::Targeted", body),
         ["choice = #{name}.new(actor: #{context.this}#{', event:' if body.join.include?('event.')})", "game.add_choice(choice) if choice.choices.any?"]]
      end

      # "up to one target": choosing none (skip_choice! -> decline!), or having
      # nothing to choose, still runs the effects after it.
      def optional_target_choice(name, point, classes, after, context)
        # "each of up to two target creatures": several targets, resolved with `targets:`.
        maximum = point.respond_to?(:max_targets) ? point.max_targets : 1
        several = !maximum.is_a?(Integer) || maximum > 1
        resolve = several ? "resolve!(targets:)" : "resolve!(target:)"
        body = [method("choices", [expand(point.target_choices, "actor")]), "def choice_amount = 0..#{maximum}\n", *classes]
        if after.empty?
          body << method(resolve, [expand(point.resolve_call, "actor")])
          adds = ["choice = #{name}.new(actor: #{context.this})", "game.add_choice(choice) if choice.choices.any?"]
        else
          # Later effects ("... on each of them") read `targets`, so keep what was chosen for `finish`.
          # A single target is kept too, as `target` (nil when none was chosen), for "... on that creature".
          resolved = several ? ["@targets = targets", expand(point.resolve_call, "actor"), "finish"] : ["@target = target", expand(point.resolve_call, "actor"), "finish"]
          body << (several ? "def targets = @targets || []\n" : "def target = @target\n")
          body << method(resolve, resolved)
          body << "def decline! = finish\n"
          body << method("finish", after)
          adds = ["choice = #{name}.new(actor: #{context.this})", "choice.choices.any? ? game.add_choice(choice) : choice.finish"]
        end
        [class_source(name, "Magic::Choice::Targeted", body), adds]
      end

      # With several targets in scope (a multi-target spell), each targeted effect
      # uses its own targets[i] in place of `target`, and an effect on an earlier
      # target ("untap it") that of the last targeted effect before it.
      def calls(list, context)
        all = leaves(effects)
        targeted = all.select(&:target_choices)
        list.map do |effect|
          call = expand(effect.resolve_call, context.this)
          index = targeted.index { _1.equal?(effect) }
          if effect.earlier_target?
            before = all[...all.index { _1.equal?(effect) }].select(&:target_choices)
            index = targeted.index { _1.equal?(before.last) }
          end
          next call unless context.targets_in_scope && targeted.size > 1 && index

          slot = "targets[#{index}]"
          body = call.gsub(/\btarget\b(?!:)/, slot)
          "if #{slot}\n#{body.gsub(/^(?=.)/, '  ')}\nend"
        end
      end

      # Effects refer to the card or permanent they belong to as Effect::THIS.
      def expand(ruby, this) = ruby.gsub(Effect::THIS, this)

      def class_source(name, base, sections)
        "class #{name} < #{base}\n#{indent(sections.join("\n"))}\nend\n"
      end

      # Statements may span several lines (a do...end block).
      def method(signature, lines)
        "def #{signature}\n#{lines.join("\n").lines.map { "  #{_1.chomp}\n" }.join}end\n"
      end

      def indent(source) = source.gsub(/^(?=.)/, "  ").chomp
    end
  end
end
