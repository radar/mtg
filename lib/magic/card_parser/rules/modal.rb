# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A modal instant or sorcery: a "Choose one —" line and a "• <effects>" line
      # per mode, merged into one rule that generates a Mode class per bullet and
      # `modes Mode1, Mode2, ...` and `choose_modes <count>`. The caster picks modes with
      # `choose_mode`; `Actions::Cast` enforces the count.
      #
      # "When ~ enters, choose one —" plus bullets is the same rule as an enters trigger
      # (`trigger: true`): each bullet becomes a trigger class of its own, and the trigger
      # queues a `ModeChoice` whose `resolve!(mode: index)` runs the chosen one. Only "choose
      # one" works there.
      #
      # "When you cast ~, choose one. If it was kicked, choose both instead." plus bullets (Depth Defiler)
      # is a cast trigger (`cast: true`): the same mode classes, based on `TriggeredAbility::CastThisSpell`;
      # a kicked spell runs every mode, otherwise the caster picks one.
      #
      # "At the beginning of combat on your turn, you may pay {E}{E}. When you do, choose one —" (Voltstorm Angel)
      # is a beginning-of-combat trigger (`kind`) that first offers the energy payment (`energy`), then the modes.
      #
      # "{2}, Sacrifice two artifacts: Choose one —" (Breya, Etherium Shaper) is an activated ability (`costs`): each
      # bullet becomes an activated ability of its own sharing those costs, so the mode is chosen by which ability is
      # activated.
      #
      # "Choose one. If ~'s additional cost was paid, choose both instead." (Pyrrhic Strike) is a spell header
      # (`all_if_paid`): `choose_modes 1, all_if_paid: true` takes every mode once the card's `kicker_cost` is paid.
      #
      # Any other event trigger row of `Trigger::KINDS` ("At the beginning of your end step", "Whenever a land you control
      # enters", "Whenever you cast a noncreature spell") takes ", choose one —" too, with an optional intervening
      # "if <condition>" (Wardens of the Cycle), read like `Trigger` reads it. "choose one that hasn't been chosen —"
      # (Demonic Pact, `unchosen`) offers only the modes this permanent hasn't chosen before (`Permanent#choose_mode!`),
      # and skipping the choice takes the first mode left, since a mode is mandatory.
      class Modal < Data.define(:choose, :modes, :trigger, :cast, :kind, :energy, :costs, :all_if_paid, :unchosen)
        include Rule

        def initialize(costs: nil, all_if_paid: false, unchosen: false, **rest) = super(costs:, all_if_paid:, unchosen:, **rest)

        HEADER = /\A(?:(?<trigger>When(?:ever)? ~ enters), )?[Cc]hoose (?<choose>one|one or both|one or more|two) [—-]\z/
        CAST_HEADER = /\AWhen you cast ~, choose one\. If (?:it|~) was kicked, choose both instead\.\z/
        COMBAT_HEADER = /\AAt the beginning of combat on your turn, (?:you may pay (?<energy>(?:\{E\})+)\. When you do, )?choose one [—-]\z/
        PAID_HEADER = /\AChoose one\. If ~'s additional cost was paid, choose both instead\.\z/
        BULLET =/\A• (?<text>.+)\z/
        ACTIVATED_HEADER = /\A(?<costs>#{ActivatedAbility::COST}(?:, #{ActivatedAbility::COST})*): [Cc]hoose one [—-]\z/
        # The end of "<trigger>[, if <condition>], choose one[ that hasn't been chosen] —"; what precedes it is a trigger row.
        TRIGGER_TAIL = /, (?:if (?<condition>[^,]+), )?choose one(?<unchosen> that hasn't been chosen)? [—-]\z/

        # "<event trigger>[, if <condition>], choose one —": the header of a modal trigger on any `Trigger::KINDS` row
        # handled as an event, its `should_perform?` condition rendered into the kind.
        def self.trigger_header(line)
          return unless (tail = TRIGGER_TAIL.match(line))

          Trigger::KINDS.each do |kind|
            next unless kind.hook == :event_handlers && kind.event && (m = /\A#{kind.pattern}\z/.match(tail.pre_match))

            condition = kind.condition.respond_to?(:call) ? kind.condition.call(m) : kind.condition
            return if condition == false

            if tail[:condition]
              ruby = Condition.parse(tail[:condition]) or return
              condition = [condition || "super", "(#{ruby.gsub(/\bsource\b/, 'actor')})"].join(" && ")
            end
            return new(choose: "one", modes: [], trigger: true, cast: false, kind: kind.with(condition:), energy: nil,
                       unchosen: !tail[:unchosen].nil?)
          end
          nil
        end

        def self.parse(line)
          if (m = ACTIVATED_HEADER.match(ActivatedAbility.expand_sacrifice_two(line)))
            new(choose: "one", modes: [], trigger: false, cast: false, kind: nil, energy: nil, costs: ActivatedAbility.costs(m[:costs]))
          elsif (m = HEADER.match(line))
            new(choose: m[:choose], modes: [], trigger: !m[:trigger].nil?, cast: false, kind: nil, energy: nil)
          elsif PAID_HEADER.match?(line)
            new(choose: "one", modes: [], trigger: false, cast: false, kind: nil, energy: nil, all_if_paid: true)
          elsif CAST_HEADER.match?(line)
            new(choose: "one", modes: [], trigger: true, cast: true, kind: nil, energy: nil)
          elsif (m = COMBAT_HEADER.match(line))
            new(choose: "one", modes: [], trigger: true, cast: false, kind: Trigger.kind_named("BeginningOfCombatTrigger"),
                energy: m[:energy]&.scan("{E}")&.size)
          elsif (header = trigger_header(line))
            header
          # A spell's {X} is the mode's `x_value` (Kozilek's Command).
          elsif (m = BULLET.match(line)) && (effect_list = Number.with_x("x_value.to_i") { EffectList.parse(m[:text]) })
            new(choose: nil, modes: [effect_list], trigger: false, cast: false, kind: nil, energy: nil)
          end
        end

        def self.merge(rules)
          headers = rules.select(&:choose)
          raise ParseError, "modal spell needs one \"Choose ... —\" line" unless headers.one?

          modes = rules.flat_map(&:modes)
          raise ParseError, "modal spell needs at least two • modes" if modes.size < 2
          raise UnsupportedCard, "a modal enters trigger only supports \"choose one\"" if headers.first.trigger && headers.first.choose != "one"

          header = headers.first
          [new(choose: header.choose, modes:, trigger: header.trigger, cast: header.cast, kind: header.kind, energy: header.energy, costs: header.costs, all_if_paid: header.all_if_paid,
              unchosen: header.unchosen)]
        end

        def kinds
          return PERMANENT_KINDS if costs
          return %i[creature instant sorcery enchantment artifact equipment aura saga planeswalker] if cast

          trigger ? PERMANENT_KINDS : %i[instant sorcery]
        end

        def hook = costs ? :activated_abilities : (kind ? kind.hook : (cast ? :cast_triggers : (:etb_triggers if trigger)))
        def class_base_name = costs ? "ModeAbility" : (kind ? kind.name : (cast ? "CastTrigger" : ("EntersTrigger" if trigger)))
        # One activated ability per mode.
        def hook_names(name) = costs ? modes.each_index.map { "#{name}#{_1 + 1}" } : [name]
        def handled_event = kind&.event
        def trigger_base = kind ? kind.base : (cast ? "TriggeredAbility::CastThisSpell" : "TriggeredAbility::EnterTheBattlefield")

        # The energy payment that precedes the mode choice, and the `call` line that starts it.
        def energy_source
          <<~RUBY
            class PayEnergyChoice < Magic::Choice::PayEnergy
              def initialize(actor:, trigger:)
                super(actor:, amount: #{energy})
                @trigger = trigger
              end

              # "When you do, choose one": a modal reflexive trigger (603.12, 700.2b).
              def resolve!(**args)
                super(**args)
                game.reflexive_trigger!(ModeChoice.new(actor:, trigger: @trigger))
              end
            end
          RUBY
        end

        # "one" => 1, "two" => 2, "one or both" => 1..2, "one or more" => 1..<modes>
        def mode_count
          case choose
          when "one" then "1"
          when "two" then "2"
          when "one or both" then "1..2"
          when "one or more" then "1..#{modes.size}"
          end
        end

        def body_source
          return if trigger || costs

          classes = modes.each_with_index.map do |effect_list, index|
            body = effect_list.spell_source(this: "card").gsub(/^(?=.)/, "  ")
            "class Mode#{index + 1} < Mode\n#{body}end\n"
          end
          [*classes, "modes #{(1..modes.size).map { "Mode#{_1}" }.join(', ')}\nchoose_modes #{mode_count}#{', all_if_paid: true' if all_if_paid}\n"].join("\n")
        end

        def class_source(name)
          if costs
            return modes.each_with_index.map do |effect_list, index|
              body = ["costs #{costs.inspect}\n", effect_list.spell_source(this: "source")].join("\n").gsub(/^(?=.)/, "  ")
              "class #{name}#{index + 1} < Magic::ActivatedAbility\n#{body}end\n"
            end.join("\n")
          end
          return unless trigger

          mode_classes = modes.each_with_index.map do |effect_list, index|
            "class Mode#{index + 1} < #{trigger_base}\n#{effect_list.trigger_source.gsub(/^(?=.)/, '  ')}end\n"
          end
          names = (1..modes.size).map { "Mode#{_1}" }.join(", ")
          start = if energy
                    "choice = PayEnergyChoice.new(actor:, trigger: self)\n  game.choices.add(choice) if choice.can_pay?"
                  elsif unchosen
                    "choice = ModeChoice.new(actor:, trigger: self)\n  game.choices.add(choice) if choice.choices.any?"
                  else
                    "game.choices.add(ModeChoice.new(actor:, trigger: self))"
                  end
          condition = ("def should_perform?\n  #{kind.condition}\nend\n" if kind&.condition)
          choice_body = if unchosen
                          <<~RUBY
                            def choices = MODES.each_index.reject { actor.mode_chosen?(_1) }

                            # Chosen as the trigger is put on the stack (700.2b); it stays chosen even if the ability
                            # is countered.
                            def mode_chosen!(mode) = actor.choose_mode!(mode)

                            # A mode is mandatory, so skipping takes the first one left.
                            def default_mode = choices.first

                            # A mode whose ability announces a target (`target_choice`) does so with the mode (603.3d).
                            def target_choice_for(mode)
                              ability = MODES.fetch(mode).new(event: @trigger.event, actor:)
                              ability.target_choice if ability.respond_to?(:target_choice)
                            end

                            def resolve!(mode:)
                              MODES.fetch(mode).new(event: @trigger.event, actor:).call
                            end
                          RUBY
                        else
                          <<~RUBY
                            def choices = MODES.each_index.to_a

                            # A mode whose ability announces a target (`target_choice`) does so with the mode (603.3d).
                            def target_choice_for(mode)
                              ability = MODES.fetch(mode).new(event: @trigger.event, actor:)
                              ability.target_choice if ability.respond_to?(:target_choice)
                            end

                            def resolve!(mode:)
                              MODES.fetch(mode).new(event: @trigger.event, actor:).call
                            end
                          RUBY
                        end
          # 700.2b: a plain modal trigger chooses its mode as it is put on the stack (`TriggeredAbility::Modal`).
          modal = !energy && !cast
          tail = if modal
                   "include TriggeredAbility::Modal\n\ndef mode_choice = ModeChoice.new(actor:, trigger: self)\n"
                 else
                   "def call\n  #{start}\nend\n"
                 end
          body = [condition, *mode_classes, (energy_source if energy), <<~RUBY].compact
            MODES = [#{names}].freeze

            class ModeChoice < Magic::Choice
              def initialize(actor:, trigger:)
                super(actor:)
                @trigger = trigger
              end

            #{choice_body.gsub(/^(?=.)/, '  ')}end

          RUBY
          body << (cast ? tail.sub("def call\n  ", "def call\n  return MODES.each { _1.new(event:, actor:).call } if spell.kicker_cost.paid?\n\n  ") : tail)
          "class #{name} < #{trigger_base}\n#{body.join("\n").gsub(/^(?=.)/, '  ')}end\n"
        end
      end
    end
  end
end
