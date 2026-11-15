# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A triggered ability: "<trigger condition>, <effects>". Each kind of
      # trigger is a row in KINDS; the effects are anything EffectList parses.
      #
      #   When ~ enters, draw a card.
      #   Landfall — Whenever a land you control enters, you gain 1 life.
      #   Whenever you cast an instant or sorcery spell, scry 1.
      #   Whenever another creature you control dies, you may draw a card.
      #   Whenever ~ enters or attacks, create a 1/1 white Soldier creature token.
      #   Whenever ~ becomes tapped, draw a card, then discard a card.
      class Trigger < Data.define(:kind, :condition, :effect_list)
        include Rule

        # hook: where the trigger class is listed (an event handler, or a
        # lifecycle list); condition: Ruby for should_perform?, or nil to keep
        # the base class's (a String, or a Proc taking the match).
        Kind = Data.define(:pattern, :name, :base, :hook, :event, :condition, :kinds)

        # Whose creature dying triggers "Whenever <who> dies" -> should_perform?
        CREATURE_DIES = {
          "another creature you control" => "you? && event.permanent != actor",
          # ~ hears its own death (leaves-the-battlefield look-back), so this is "a creature you control".
          "~ or another creature you control" => "you?",
          "another nontoken creature you control" => "you? && event.permanent != actor && !event.permanent.token?",
          "a nontoken creature you control" => "you? && !event.permanent.token?",
          "another nontoken creature" => "event.permanent != actor && !event.permanent.token?",
          "a modified creature you control" => "you? && event.permanent.modified?",
          "another modified creature you control" => "you? && event.permanent != actor && event.permanent.modified?",
          "a creature you control" => "you?",
          "a creature an opponent controls" => "opponent?",
          "a nontoken creature an opponent controls" => "opponent? && !event.permanent.token?",
          "another creature" => "event.permanent != actor",
          "a creature" => nil
        }.freeze
        # Whose life gain triggers "Whenever <who> gain(s) life" -> should_perform?
        LIFE_GAINERS = { "you" => "you?", "an opponent" => "opponent?", "a player" => nil }.freeze
        ENTERS_UNDER_YOUR_CONTROL = "(?:you control enters|enters(?: the battlefield)? under your control)"
        # "When" and "Whenever" are interchangeable here.
        WHEN = "When(?:ever)?"
        # A creature type ("Goblin"), and "Elf or Faerie".
        TYPE = "(?<type>#{PermanentTarget::CREATURE_TYPES})"
        TYPES = "#{TYPE}(?: or (?<type2>#{PermanentTarget::CREATURE_TYPES}))?"
        # Ruby for "is a <type>" from the match: "event.permanent.type?(\"Elf\") || ...".
        TYPE_CHECK = lambda do |m|
          [m[:type], m[:type2]].compact.map { "event.permanent.type?(#{_1.inspect})" }.join(" || ").then { m[:type2] ? "(#{_1})" : _1 }
        end

        COLORS = %w[white blue black red green].freeze
        # "an opponent casts a [<colour> [or <colour>]] [<type> [or <type>]] spell" -> should_perform? (Mindsparker).
        OPPONENT_SPELL = lambda do |m|
          checks = ["opponent?"]
          colors = [m[:color], m[:color2]].compact.map { "spell.colors.include?(:#{_1})" }
          checks << (colors.one? ? colors.first : "(#{colors.join(' || ')})") if colors.any?
          types = [m[:type], m[:type2]].compact.map { "spell.type?(#{_1.capitalize.inspect})" }
          checks << (types.one? ? types.first : "(#{types.join(' || ')})") if types.any?
          checks.join(" && ")
        end

        # "When ~ enters or attacks" (see merge).
        CAST_AND_ATTACKS = "CastAndAttacksTrigger"
        CAST_AND_DIES = "CastAndDiesTrigger"
        ENTERS_AND_THIRD_DRAW = "EntersAndThirdDrawTrigger"
        ENTERS_AND_BIG_CAST = "EntersAndBigSpellCastTrigger"
        # "When you cycle ~": the card is in the graveyard, so it works from there. "cast or cycle" is two triggers.
        CYCLED = "CycledTrigger"
        CAST_OR_CYCLE = "CastOrCycleTrigger"
        ENTERS_OR_ATTACKS = "EntersOrAttacksTrigger"
        # "When ~ enters or dies" (see merge).
        ENTERS_OR_DIES = "EntersOrDiesTrigger"
        # "Whenever ~ enters or transforms into ~" (a double-faced card; see merge).
        ENTERS_OR_TRANSFORMS = "EntersOrTransformsTrigger"
        # "Whenever ~ enters or becomes tapped" (see merge).
        ENTERS_OR_TAPPED = "EntersOrBecomesTappedTrigger"
        # "Whenever you scry or surveil" (see merge).
        SCRY_OR_SURVEIL = "ScryOrSurveilTrigger"
        # "Whenever a legendary creature you control enters", "... another green creature ...", "a nontoken creature ...":
        # qualifiers on the creature that entered -> checks on `event.permanent`.
        ENTERING_QUALIFIERS = {
          "legendary" => "event.permanent.legendary?", "token" => "event.permanent.token?", "nontoken" => "!event.permanent.token?",
          "artifact" => "event.permanent.artifact?", "enchantment" => "event.permanent.enchantment?",
          **COLORS.to_h { [_1, "event.permanent.colors.include?(:#{_1})"] }
        }.freeze

        KINDS = [
          Kind.new(/#{WHEN} ~ enters(?: the battlefield)?/, "EntersTrigger", "TriggeredAbility::EnterTheBattlefield",
                   :etb_triggers, nil, nil, PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ enters(?: the battlefield)? or attacks/, ENTERS_OR_ATTACKS, nil, nil, nil, nil, %i[creature]),
          Kind.new(/#{WHEN} ~ enters(?: the battlefield)? or dies/, ENTERS_OR_DIES, nil, nil, nil, nil, %i[creature]),
          Kind.new(/#{WHEN} ~ enters(?: the battlefield)? or becomes tapped/, ENTERS_OR_TAPPED, nil, nil, nil, nil, %i[creature]),
          Kind.new(/When you cast or cycle ~/, CAST_OR_CYCLE, nil, nil, nil, nil, PERMANENT_KINDS),
          Kind.new(/When you cycle ~/, CYCLED, "TriggeredAbility", :event_handlers, "Events::CardCycled", "event.card == actor", PERMANENT_KINDS),
          Kind.new(/When you cast ~ and (?:when|whenever) ~ attacks/, CAST_AND_ATTACKS, nil, nil, nil, nil, %i[creature]),
          Kind.new(/When you cast ~ and (?:when|whenever) ~ dies/, CAST_AND_DIES, nil, nil, nil, nil, %i[creature]),
          Kind.new(/When ~ enters(?: the battlefield)? and whenever you draw your third card (?:each|in a) turn/, ENTERS_AND_THIRD_DRAW, nil, nil, nil, nil, %i[creature]),
          Kind.new(/When ~ enters(?: the battlefield)? and whenever you cast a spell with mana value 4 or greater/, ENTERS_AND_BIG_CAST, nil, nil, nil, nil, PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ enters(?: the battlefield)? or transforms into ~/, ENTERS_OR_TRANSFORMS, nil, nil, nil, nil, %i[creature planeswalker]),
          Kind.new(/#{WHEN} ~ transforms into ~/, "TransformedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::PermanentTransformed", "event.permanent == actor", %i[creature planeswalker]),
          Kind.new(/When ~ exploits a creature/, "ExploitedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::Exploited", "event.permanent == actor", %i[creature]),
          Kind.new(/#{WHEN} a creature you control exploits a creature/, "CreatureExploitedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::Exploited", "event.permanent.controller == controller", PERMANENT_KINDS),
          Kind.new(/#{WHEN} you scry or surveil/, SCRY_OR_SURVEIL, nil, nil, nil, "you?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} you scry/, "ScryTrigger", "TriggeredAbility", :event_handlers, "Events::Scry", "you?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} you surveil/, "SurveilTrigger", "TriggeredAbility", :event_handlers, "Events::Surveil", "you?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ dies/, "DiesTrigger", "TriggeredAbility::Death", :death_triggers, nil, nil, %i[creature]),
          Kind.new(/#{WHEN} ~ leaves the battlefield/, "LeavesTrigger", "TriggeredAbility::LeaveTheBattlefield",
                   :ltb_triggers, nil, nil, PERMANENT_KINDS),
          Kind.new(/#{WHEN} a token you control leaves the battlefield/, "TokenLeavesTrigger", "TriggeredAbility",
                   :event_handlers, "Events::LeftTheBattlefield",
                   "event.permanent.token? && event.permanent.controller == controller", PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>#{CREATURE_DIES.keys.join('|')}) dies/, "CreatureDiesTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CreatureDied", ->(m) { CREATURE_DIES.fetch(m[:who]) }, PERMANENT_KINDS),
          # "Whenever a creature dealt damage by ~ this turn dies, ..." (Predator Ooze).
          Kind.new(/#{WHEN} a creature dealt damage by ~ this turn dies/, "DamagedCreatureDiesTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CreatureDied",
                   "event_this_turn?(Events::DamageDealt) { |e| e.source == actor && e.target == event.permanent }", PERMANENT_KINDS),
          Kind.new(/#{WHEN} a nontoken, non-(?<type>#{PermanentTarget::CREATURE_TYPES}) creature you control dies/, "NontokenNonTribalDiesTrigger",
                   "TriggeredAbility", :event_handlers, "Events::CreatureDied",
                   ->(m) { "you? && !event.permanent.token? && !event.permanent.type?(#{m[:type].inspect})" }, PERMANENT_KINDS),
          Kind.new(/#{WHEN} another creature or artifact you control is put into a graveyard from the battlefield/,
                   "CreatureOrArtifactToGraveyardTrigger", "TriggeredAbility", :event_handlers, "Events::LeftTheBattlefield",
                   "event.to.graveyard? && event.permanent != actor && event.permanent.controller == controller && " \
                   "(event.permanent.creature? || event.permanent.artifact?)", PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>a|another) creature is exiled from the battlefield/, "CreatureExiledTrigger", "TriggeredAbility",
                   :event_handlers, "Events::LeftTheBattlefield",
                   ->(m) { "event.permanent.creature? && event.to.exile?#{' && event.permanent != actor' if m[:who] == 'another'}" },
                   PERMANENT_KINDS),
          # "Whenever ~ or another Vampire you control dies, ..." (Kalastria Highborn): ~ hears its own death.
          Kind.new(/#{WHEN} (?<itself>~ or )?another #{TYPES} you control dies/, "TribalDiesTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CreatureDied",
                   lambda { |m|
                     next "you? && (event.permanent == actor || #{TYPE_CHECK.(m)})" if m[:itself]

                     "you? && event.permanent != actor && #{TYPE_CHECK.(m)}"
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} an? #{TYPES} creature you control dies/, "TribalCreatureDiesTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CreatureDied", ->(m) { "you? && #{TYPE_CHECK.(m)}" }, PERMANENT_KINDS),
          # "Whenever a Rat dies, ..." (anyone's).
          Kind.new(/#{WHEN} an? #{TYPES} dies/, "AnyTribalDiesTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CreatureDied", ->(m) { TYPE_CHECK.(m) }, PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<itself>~ or )?another (?<nontoken>nontoken )?#{TYPES} you control enters/, "TribalEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   lambda { |m|
                     typed = "#{'!event.permanent.token? && ' if m[:nontoken]}#{TYPE_CHECK.(m)}"
                     next "under_your_control? && event.permanent != actor && #{typed}" unless m[:itself]

                     "under_your_control? && (event.permanent == actor || #{m[:nontoken] ? "(#{typed})" : typed})"
                   },
                   PERMANENT_KINDS),
          # "... a permanent you control of the chosen type enters, ..." (Dawn-Blessed Pennant): the type stored by
          # `Rules::ChooseCreatureType`.
          Kind.new(/#{WHEN} a permanent you control of the chosen type enters/, "ChosenTypeEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   "under_your_control? && actor.chosen_creature_type && event.permanent.type?(actor.chosen_creature_type)",
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} an? #{TYPES} you control enters/, "TribalEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   ->(m) { "under_your_control? && #{TYPE_CHECK.(m)}" }, PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>another|an?) (?<ctype>artifact|enchantment) you control enters/, "CardTypeEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   lambda { |m|
                     other = "event.permanent != actor && " if m[:who].downcase == "another"
                     "under_your_control? && #{other}event.permanent.type?(#{m[:ctype].capitalize.inspect})"
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ becomes tapped/, "BecomesTappedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::PermanentTapped", "event.permanent == actor", PERMANENT_KINDS),
          # "When this Class becomes level 2, ..." (Stormchaser's Talent): Permanent#level_up!'s event.
          Kind.new(/When ~ becomes level (?<level>\d+)/, "LevelGainedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::ClassLevelGained", ->(m) { "event.permanent == actor && event.level == #{m[:level].to_i}" }, %i[class]),
          # "Whenever ~ becomes tapped while it has a -1/-1 counter on it, ..." (Encumbered Reejerey).
          Kind.new(/#{WHEN} ~ becomes tapped while (?<state>it has an? [\w+\/-]+ counter on it)/, "BecomesTappedWhileTrigger",
                   "TriggeredAbility", :event_handlers, "Events::PermanentTapped",
                   ->(m) { "event.permanent == actor && (#{Condition.parse(m[:state].sub('it has', '~ has'))&.gsub(/\bsource\b/, 'actor')})" },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} another creature #{ENTERS_UNDER_YOUR_CONTROL}/, "CreatureEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   "another_creature? && under_your_control?", PERMANENT_KINDS),
          # "Whenever a creature you control enters, ..." (Impact Tremors): ~ itself counts too.
          Kind.new(/#{WHEN} a creature #{ENTERS_UNDER_YOUR_CONTROL}/, "AnyCreatureEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   "creature? && under_your_control?", PERMANENT_KINDS),
          # "Whenever a creature you control explores [a land card / a nonland card], ..." (Wildgrowth Walker): the event
          # carries the revealed card (none when the library was empty, which is neither).
          Kind.new(/#{WHEN} a creature you control explores(?: an? (?<revealed>land|nonland) card)?/, "CreatureExploresTrigger",
                   "TriggeredAbility", :event_handlers, "Events::PermanentExplored",
                   ->(m) { ["event.permanent.controller == controller", ("event.#{m[:revealed]}?" if m[:revealed])].compact.join(" && ") },
                   PERMANENT_KINDS),
          # "... enters while ~ has a -1/-1 counter on it, ..." (Reluctant Dounguard): a state condition on ~ as well.
          Kind.new(/#{WHEN} another creature #{ENTERS_UNDER_YOUR_CONTROL} while (?<state>~ has an? [\w+\/-]+ counter on it)/, "CreatureEntersWhileTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   ->(m) { "another_creature? && under_your_control? && (#{Condition.parse(m[:state])&.gsub(/\bsource\b/, 'actor')})" },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} another nontoken creature #{ENTERS_UNDER_YOUR_CONTROL}/, "NontokenCreatureEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   "another_creature? && under_your_control? && !event.permanent.token?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} another non-(?<type>#{PermanentTarget::CREATURE_TYPES}) creature #{ENTERS_UNDER_YOUR_CONTROL}/, "NonTribalCreatureEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   ->(m) { "another_creature? && under_your_control? && !event.permanent.type?(#{m[:type].inspect})" }, PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>another|a) colorless creature you control enters/, "ColorlessCreatureEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   ->(m) { "under_your_control? && event.permanent.creature? && event.permanent.colorless?#{' && event.permanent != actor' if m[:who] == 'another'}" },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} a creature an opponent controls enters/, "OpponentCreatureEntersTrigger",
                   "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   "creature? && event.permanent.controller != controller", PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>another|an?) (?<quals>(?:(?:#{ENTERING_QUALIFIERS.keys.join('|')}) )+)creature #{ENTERS_UNDER_YOUR_CONTROL}/,
                   "QualifiedCreatureEntersTrigger", "TriggeredAbility::EnterTheBattlefield", :event_handlers, "Events::EnteredTheBattlefield",
                   lambda { |m|
                     checks = m[:quals].split.map { ENTERING_QUALIFIERS.fetch(_1) }
                     [m[:who] == "another" ? "another_creature?" : "creature?", "under_your_control?", *checks].join(" && ")
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} a token #{ENTERS_UNDER_YOUR_CONTROL}/, "TokenEntersTrigger", "TriggeredAbility::EnterTheBattlefield",
                   :event_handlers, "Events::EnteredTheBattlefield", "under_your_control? && event.permanent.token?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} a Gate you control enters/, "GateEntersTrigger", "TriggeredAbility::EnterTheBattlefield",
                   :event_handlers, "Events::EnteredTheBattlefield", 'under_your_control? && event.permanent.type?("Gate")',
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} a land #{ENTERS_UNDER_YOUR_CONTROL}/, "LandfallTrigger", "TriggeredAbility::Landfall",
                   :event_handlers, "Events::Landfall", "you?", PERMANENT_KINDS),
          # "... for the first time during each of your turns" / "... for the first time each turn" (Vanguard Seraph).
          Kind.new(/#{WHEN} you gain life for the first time (?:(?<yours>during each of your turns)|each turn)/, "FirstLifeGainTrigger", "TriggeredAbility",
                   :event_handlers, "Events::LifeGain",
                   lambda { |m|
                     "you? && #{'controllers_turn? && ' if m[:yours]}" \
                       "game.current_turn.events.count { |e| e.is_a?(Events::LifeGain) && e.player == controller } == 1"
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>you|an opponent|a player) gains? life/, "LifeGainTrigger", "TriggeredAbility",
                   :event_handlers, "Events::LifeGain", ->(m) { LIFE_GAINERS.fetch(m[:who]) }, PERMANENT_KINDS),
          # "Whenever an opponent loses life, you gain that much life." (Bloodthirsty Conqueror): "that much" is `event.life`.
          Kind.new(/#{WHEN} (?<who>you|an opponent|a player) loses? life/, "LifeLossTrigger", "TriggeredAbility",
                   :event_handlers, "Events::LifeLoss", ->(m) { LIFE_GAINERS.fetch(m[:who]) }, PERMANENT_KINDS),
          Kind.new(/At the beginning of your upkeep/, "UpkeepTrigger", "TriggeredAbility::BeginningOfYourUpkeep",
                   :event_handlers, "Events::BeginningOfUpkeep", nil, PERMANENT_KINDS),
          Kind.new(/At the beginning of your first main phase/, "MainPhaseTrigger", "TriggeredAbility",
                   :event_handlers, "Events::FirstMainPhase", "event.active_player == controller", PERMANENT_KINDS),
          Kind.new(/At the beginning of combat on your turn/, "BeginningOfCombatTrigger", "TriggeredAbility",
                   :event_handlers, "Events::BeginningOfCombat", "event.active_player == controller", PERMANENT_KINDS),
          # "At the beginning of each combat, ..." (Desecration Demon): every player's turn.
          Kind.new(/At the beginning of each combat/, "EachCombatTrigger", "TriggeredAbility",
                   :event_handlers, "Events::BeginningOfCombat", nil, PERMANENT_KINDS),
          Kind.new(/At the beginning of your end step, if another creature entered the battlefield under your control this turn/,
                   "EndStepIfCreatureEnteredTrigger", "TriggeredAbility::BeginningOfEndStep",
                   :event_handlers, "Events::BeginningOfEndStep",
                   "controllers_end_step? && creature_entered_this_turn?(except: actor)",
                   PERMANENT_KINDS),
          Kind.new(/At the beginning of your end step, if you gained life this turn/,
                   "EndStepIfGainedLifeTrigger", "TriggeredAbility::BeginningOfEndStep",
                   :event_handlers, "Events::BeginningOfEndStep",
                   "controllers_end_step? && event_this_turn?(Events::LifeGain) { |e| e.player == controller }",
                   PERMANENT_KINDS),
          Kind.new(/At the beginning of your end step/, "EndStepTrigger", "TriggeredAbility::BeginningOfEndStep",
                   :event_handlers, "Events::BeginningOfEndStep", "controllers_end_step?", PERMANENT_KINDS),
          Kind.new(/At the beginning of each end step, if you put a counter on a creature this turn/,
                   "EachEndStepIfCounterPutTrigger", "TriggeredAbility::BeginningOfEndStep",
                   :event_handlers, "Events::BeginningOfEndStep",
                   "event_this_turn?(Events::CounterAddedToPermanent) { |e| e.permanent.creature? && e.source&.controller == controller }",
                   PERMANENT_KINDS),
          # "At the beginning of the end step" (Ball Lightning) is every end step too.
          Kind.new(/At the beginning of (?:each|the) end step/, "EachEndStepTrigger", "TriggeredAbility::BeginningOfEndStep",
                   :event_handlers, "Events::BeginningOfEndStep", nil, PERMANENT_KINDS),
          Kind.new(/#{WHEN} you gain life/, "LifeGainTrigger", "TriggeredAbility", :event_handlers, "Events::LifeGain", "you?",
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>you|an opponent) draws? a card/, "CardDrawTrigger", "TriggeredAbility", :event_handlers,
                   "Events::CardDraw", ->(m) { m[:who] == "you" ? "you?" : "opponent?" }, PERMANENT_KINDS),
          Kind.new(/#{WHEN} you draw your second card each turn/, "SecondCardDrawTrigger", "TriggeredAbility", :event_handlers,
                   "Events::CardDraw",
                   "you? && game.current_turn.events.count { |e| e.is_a?(Events::CardDraw) && e.player == event.player } == 2",
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} you draw your third card (?:each|in a) turn/, "ThirdCardDrawTrigger", "TriggeredAbility", :event_handlers,
                   "Events::CardDraw",
                   "you? && game.current_turn.events.count { |e| e.is_a?(Events::CardDraw) && e.player == event.player } == 3",
                   PERMANENT_KINDS),
          Kind.new(/At the beginning of each player's draw step/, "DrawStepTrigger", "TriggeredAbility", :event_handlers,
                   "Events::DrawStep", nil, PERMANENT_KINDS),
          Kind.new(/#{WHEN} an? (?:(?<color>#{COLORS.join('|')}) )?creature you control attacks/, "CreatureAttacksTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CreatureAttacked",
                   lambda { |m|
                     ["event.attacker.controller == controller", *("event.attacker.colors.include?(:#{m[:color]})" if m[:color])].join(" && ")
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} a creature you control attacks alone/, "CreatureAttacksAloneTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared",
                   "event.active_player == controller && event.attacks.one? && event.attacks.first.attacker.controller == controller",
                   PERMANENT_KINDS),
          # "Whenever equipped creature becomes untapped, ..." (Fishing Pole).
          Kind.new(/#{WHEN} (?:equipped|enchanted) creature becomes untapped/, "AttachedCreatureUntapsTrigger", "TriggeredAbility",
                   :event_handlers, "Events::PermanentUntapped", "actor.attached_to && event.permanent == actor.attached_to",
                   %i[equipment aura]),
          # "Whenever an opponent discards a card, ..." (Tinybones, Bauble Burglar): "it" is `event.card`.
          Kind.new(/#{WHEN} (?<who>you|an opponent|a player) discards? a card/, "CardDiscardedTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CardDiscarded", ->(m) { LIFE_GAINERS.fetch(m[:who]) }, PERMANENT_KINDS),
          # "When you sacrifice ~, ..." (Ordeal of Nylea).
          Kind.new(/When you sacrifice ~/, "SacrificedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::PermanentSacrificed", "event.permanent == actor", PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?:equipped|enchanted) creature attacks/, "AttachedCreatureAttacksTrigger", "TriggeredAbility", :event_handlers,
                   "Events::CreatureAttacked", "actor.attached_to && event.attacker == actor.attached_to", %i[equipment aura]),
          # "Whenever equipped creature deals combat damage to a player, create a Treasure token." (Goldvein Pick).
          Kind.new(/#{WHEN} (?:equipped|enchanted) creature deals combat damage to a player/, "AttachedCreatureCombatDamageTrigger",
                   "TriggeredAbility", :event_handlers, "Events::CombatDamageDealt",
                   "actor.attached_to && event.source == actor.attached_to && event.target.is_a?(Magic::Player)", %i[equipment aura]),
          Kind.new(/#{WHEN} one or more creatures you control attack/, "CreaturesAttackTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared", "event.active_player == controller && event.attacks.any?", PERMANENT_KINDS),
          Kind.new(%r{#{WHEN} (?:you put one or more (?<counter>[\w+/-]+) counters on|one or more (?<counter>[\w+/-]+) counters are put on) ~},
                   "CountersPutOnThisTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CounterAddedToPermanent",
                   lambda { |m|
                     counter = "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}"
                     "event.permanent == actor && Counters[event.counter_type] == #{counter} && (event.source.nil? || event.source.controller == controller)"
                   },
                   PERMANENT_KINDS),
          # "Whenever one or more +1/+1 counters are put on another non-Hydra creature you control, ..." (Wildwood
          # Scourge): one trigger per placement (`Events::CounterAddedToPermanent` carries the amount).
          Kind.new(%r{#{WHEN} one or more (?<counter>[\w+/-]+) counters are put on (?<who>another|a) (?:non-(?<type>#{PermanentTarget::CREATURE_TYPES}) )?creature you control},
                   "CountersPutOnCreatureTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CounterAddedToPermanent",
                   lambda { |m|
                     counter = "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}"
                     ["Counters[event.counter_type] == #{counter}", "event.permanent.creature?", "event.permanent.controller == controller",
                      ("event.permanent != actor" if m[:who] == "another"), ("!event.permanent.type?(#{m[:type].inspect})" if m[:type])].compact.join(" && ")
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} a source you control deals noncombat damage to an opponent/, "NoncombatDamageToOpponentTrigger",
                   "TriggeredAbility", :event_handlers, "Events::DamageDealt",
                   "!event.combat? && event.target.is_a?(Magic::Player) && event.target != controller && " \
                   "event.source.respond_to?(:controller) && event.source.controller == controller",
                   PERMANENT_KINDS),
          # Also without a keyword: "Whenever a creature you control deals combat damage to a player" (Kaito, Cunning Infiltrator).
          Kind.new(/#{WHEN} a creature you control(?: with (?<keyword>deathtouch|lifelink|flying|trample))? deals combat damage to a player/,
                   "KeywordCreatureCombatDamageTrigger", "TriggeredAbility", :event_handlers, "Events::CombatDamageDealt",
                   lambda { |m|
                     "event.source.is_a?(Magic::Permanent) && event.source.creature? && event.source.controller == controller && " \
                       "#{"event.source.#{m[:keyword]}? && " if m[:keyword]}event.target.is_a?(Magic::Player)"
                   },
                   PERMANENT_KINDS),
          # "Whenever a creature you control deals combat damage during your turn, put that many +1/+1 counters on it."
          # (Quilled Greatwurm): "it" is the creature that dealt the damage (`event.source`). Once per creature per damage
          # step (`Events::CombatDamageStepDealt`), with the step's total damage, however it was divided.
          Kind.new(/#{WHEN} a creature you control deals combat damage during your turn/, "CreatureCombatDamageOnYourTurnTrigger",
                   "TriggeredAbility", :event_handlers, "Events::CombatDamageStepDealt",
                   "controllers_turn? && event.source.is_a?(Magic::Permanent) && event.source.creature? && event.source.controller == controller",
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} (?<who>you sacrifice|a player sacrifices) (?:an?|(?<another>another)) (?<nontoken>nontoken )?(?<type>[\w-]+)(?: token)?/, "SacrificeTrigger",
                   "TriggeredAbility", :event_handlers, "Events::PermanentSacrificed",
                   lambda { |m|
                     checks = []
                     checks << "!event.permanent.token?" if m[:nontoken]
                     checks << "event.permanent.controller == controller" if m[:who] == "you sacrifice"
                     checks << "event.permanent != actor" if m[:another]
                     type = m[:type].downcase == "permanent" ? nil : m[:type][0].upcase + m[:type][1..]
                     checks << "event.permanent.type?(#{type.inspect})" if type
                     checks.empty? ? nil : checks.join(" && ")
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ becomes tapped/, "BecomesTappedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::PermanentTapped", "event.permanent == actor", PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ attacks an opponent/, "AttacksOpponentTrigger", "TriggeredAbility", :event_handlers,
                   "Events::AttackDeclared", "event.attack.attacker == actor && event.attack.target.is_a?(Magic::Player)", %i[creature]),
          Kind.new(/#{WHEN} ~ attacks/, "AttacksTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared", "event.attacks.any? { _1.attacker == actor }", %i[creature]),
          # "Whenever ~ attacks for the first time each turn, ..." (Aurelia, the Warleader): the turn's log already holds
          # this attack, so it's the first when exactly one declaration includes ~.
          Kind.new(/#{WHEN} ~ attacks for the first time each turn/, "AttacksFirstTimeTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared",
                   "event.attacks.any? { _1.attacker == actor } && " \
                   "game.current_turn.events.count { |e| e.is_a?(Events::FinalAttackersDeclared) && e.attacks.any? { _1.attacker == actor } } == 1",
                   %i[creature]),
          # "Whenever ~ attacks while you control a creature with power 4 or greater, ..." (Courageous Goblin): a
          # `Condition` checked as it attacks. A condition `Condition` doesn't know leaves the line unparsed.
          Kind.new(/#{WHEN} ~ attacks while (?<state>[^,]+)/, "AttacksWhileTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared",
                   lambda { |m|
                     state = Condition.parse(m[:state]) or next false
                     "event.attacks.any? { _1.attacker == actor } && (#{state.gsub(/\bsource\b/, 'actor')})"
                   },
                   %i[creature]),
          # "Mobilize N" is rewritten to this by `parse`; it fires like an attack trigger.
          Kind.new(/#{WHEN} ~ mobilizes/, "MobilizeTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared", "event.attacks.any? { _1.attacker == actor }", %i[creature]),
          Kind.new(/#{WHEN} you cast your second spell each turn/, "FlurryTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "you? && second_spell_this_turn?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} a player casts their second spell each turn/, "AnyPlayerFlurryTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "second_spell_this_turn?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} two or more creatures attack/, "TwoOrMoreCreaturesAttackTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared", "event.attacks.count >= 2", PERMANENT_KINDS),
          # "Whenever you attack with three or more creatures, ..." (Armasaur Guide).
          Kind.new(/#{WHEN} you attack with (?<amount>\d+|\w+) or more creatures/, "AttackWithManyTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared",
                   ->(m) { "event.active_player == controller && event.attacks.count >= #{Number.parse(m[:amount])}" }, PERMANENT_KINDS),
          Kind.new(/#{WHEN} you attack/, "YouAttackTrigger", "TriggeredAbility", :event_handlers,
                   "Events::FinalAttackersDeclared", "event.active_player == controller && event.attacks.any?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} ~ deals combat damage to (?:a player|an opponent)(?<walker> or planeswalker)?/, "CombatDamageTrigger", "TriggeredAbility",
                   :event_handlers, "Events::CombatDamageDealt",
                   lambda { |m|
                     targets = m[:walker] ? "(event.target.is_a?(Magic::Player) || event.target.planeswalker?)" : "event.target.is_a?(Magic::Player)"
                     "event.source == actor && #{targets}"
                   },
                   %i[creature]),
          Kind.new(%r{#{WHEN} the last (?<counter>[\w+/-]+) counter is removed from ~}, "LastCounterRemovedTrigger",
                   "TriggeredAbility", :event_handlers, "Events::CounterRemoved",
                   lambda { |m|
                     counter = "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}"
                     "event.permanent == actor && Counters[event.counter_type] == #{counter} && actor.counters.of_type(#{counter}).none?"
                   },
                   PERMANENT_KINDS),
          # "When there are four or more page counters on ~, ..." (Mazemind Tome): a state trigger, checked as a counter
          # of that type is put on ~; it doesn't trigger again while it is waiting or on the stack (rule 603.8).
          Kind.new(%r{When there are (?<amount>\w+) or more (?<counter>[\w+/-]+) counters on ~}, "CounterThresholdTrigger",
                   "TriggeredAbility", :event_handlers, "Events::CounterAddedToPermanent",
                   lambda { |m|
                     counter = "Counters::#{Magic::Counters[m[:counter].downcase].name.split('::').last}"
                     "event.permanent == actor && actor.counters.of_type(#{counter}).count >= #{Number.parse(m[:amount])} && " \
                       "[*game.pending_triggers, *game.stack.abilities].none? { _1.is_a?(self.class) && _1.actor == actor }"
                   },
                   PERMANENT_KINDS),
          Kind.new(/When you cast ~/, "CastTrigger", "TriggeredAbility::CastThisSpell", :cast_triggers, nil, nil,
                   %i[creature instant sorcery enchantment artifact equipment aura saga planeswalker]),
          Kind.new(/#{WHEN} you cast a colorless spell(?! with mana value)/, "ColorlessSpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "you? && spell.colors.empty?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} you cast an? (?:(?<colorless>colorless) )?(?:(?<type>creature) )?spell with mana value (?<values>\d+(?:, \d+)*,? or \d+|\d+ or greater)/,
                   "ManaValueSpellCastTrigger", "TriggeredAbility::SpellCast", :event_handlers, "Events::SpellCast",
                   lambda { |m|
                     test = if m[:values].end_with?("or greater")
                              "spell.mana_value >= #{m[:values].to_i}"
                            else
                              "[#{m[:values].scan(/\d+/).join(', ')}].include?(spell.mana_value)"
                            end
                     ["you?", ("spell.colors.empty?" if m[:colorless]), ("spell.type?(\"Creature\")" if m[:type]), test]
                       .compact.join(" && ")
                   },
                   # Instants and sorceries too: Ugin's Binding triggers from the graveyard.
                   PERMANENT_KINDS + %i[instant sorcery]),
          # "Whenever you cast a spell of the chosen type, ..." (Chronicle of Victory): the type stored by
          # `Rules::ChooseCreatureType`.
          Kind.new(/#{WHEN} you cast a spell of the chosen type/, "ChosenTypeSpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast",
                   "you? && actor.chosen_creature_type && spell.type?(actor.chosen_creature_type)", PERMANENT_KINDS),
          # "Whenever you cast a spell of the chosen color, ..." (Diamond Mare): the colour stored by `Rules::ChooseColor`.
          Kind.new(/#{WHEN} you cast a spell of the chosen color/, "ChosenColorSpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast",
                   "you? && actor.card.chosen_color && spell.colors.include?(actor.card.chosen_color)", PERMANENT_KINDS),
          # The cast half of "When ~ enters and whenever you cast a spell with mana value 4 or greater" (see merge).
          Kind.new(/(?!)/, "BigSpellCastTrigger", "TriggeredAbility::SpellCast", :event_handlers, "Events::SpellCast",
                   "you? && spell.mana_value >= 4", PERMANENT_KINDS),
          Kind.new(/#{WHEN} you cast a creature spell with power (?<power>\d+) or greater/, "PowerSpellCastTrigger",
                   "TriggeredAbility::SpellCast", :event_handlers, "Events::SpellCast",
                   ->(m) { "you? && spell.creature? && spell.base_power.to_i >= #{m[:power].to_i}" },
                   PERMANENT_KINDS),
          # "Whenever you cast a spell that targets ~" / "an Aura spell that targets ~" / "a player casts a spell that targets ~".
          Kind.new(/#{WHEN} (?<who>you cast|a player casts) an? (?:(?<type>[\w-]+) )?spell that targets ~/, "TargetedSpellCastTrigger",
                   "TriggeredAbility::SpellCast", :event_handlers, "Events::SpellCast",
                   lambda { |m|
                     checks = [m[:who] == "you cast" ? "you?" : nil, ("spell.type?(#{m[:type].capitalize.inspect})" if m[:type]),
                               "event.targets.include?(actor)"]
                     checks.compact.join(" && ")
                   },
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} you cast an? (?<types>[\w-]+(?: or [\w-]+)?) spell/, "SpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast",
                   lambda { |m|
                     types = m[:types].split(" or ").map do |type|
                       type.start_with?("non") ? "!spell.type?(#{type.delete_prefix('non').capitalize.inspect})" : "spell.type?(#{type.capitalize.inspect})"
                     end
                     "you? && #{types.size == 1 ? types.first : "(#{types.join(' || ')})"}"
                   },
                   PERMANENT_KINDS),
          # "Whenever you cast a spell, ..." (Ramos, Dragon Engine): any spell.
          Kind.new(/#{WHEN} you cast a spell/, "YouCastSpellTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "you?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} an opponent casts an? (?:(?<color>#{COLORS.join('|')})(?: or (?<color2>#{COLORS.join('|')}))? )?(?:(?<type>instant|sorcery|creature|artifact|enchantment|planeswalker)(?: or (?<type2>instant|sorcery|creature|artifact|enchantment|planeswalker))? )?spell/,
                   "OpponentSpellCastTrigger", "TriggeredAbility::SpellCast", :event_handlers, "Events::SpellCast", OPPONENT_SPELL, PERMANENT_KINDS),
          Kind.new(/#{WHEN} a player casts a noncreature spell/, "NoncreatureSpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "!spell.creature?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} a player casts a spell, if no mana was spent to cast it/, "FreeSpellTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "!mana_cost.respond_to?(:mana_spent) || mana_cost.mana_spent.values.sum.zero?",
                   PERMANENT_KINDS),
          # Any spell by anyone (Kaito, Cunning Infiltrator's emblem); after the narrower "a player casts ..." rows.
          Kind.new(/#{WHEN} a player casts a spell/, "AnySpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", nil, PERMANENT_KINDS),
          Kind.new(/#{WHEN} you get one or more \{E\}/, "EnergyGainedTrigger", "TriggeredAbility", :event_handlers,
                   "Events::CounterAddedToPlayer", "event.player == controller && Counters[event.counter_type] == Counters::Energy",
                   PERMANENT_KINDS),
          Kind.new(/#{WHEN} you cast a spell during an opponent's turn/, "OpponentsTurnSpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "you? && !controllers_turn?", PERMANENT_KINDS),
          Kind.new(/#{WHEN} you cast a spell from anywhere other than your hand/, "NonHandSpellCastTrigger", "TriggeredAbility::SpellCast",
                   :event_handlers, "Events::SpellCast", "you? && !event.cast_from_hand?", PERMANENT_KINDS),
          # Cards that arrive together (a mill, a sweeper) all queue before any resolves, so only the first queues a trigger.
          Kind.new(%r{#{WHEN} one or more permanent cards are put into your graveyard from anywhere while ~ has a -1/-1 counter on it},
                   "PermanentCardsToGraveyardTrigger", "TriggeredAbility", :event_handlers, "Events::CardEnteredZone",
                   "event.to.graveyard? && event.to.owner == controller && event.card.permanent? && " \
                   "actor.counters.of_type(Counters::Minus1Minus1).any? && " \
                   "[*game.pending_triggers, *game.stack.abilities].none? { _1.is_a?(self.class) && _1.actor == actor }",
                   %i[creature])
        ].freeze

        # An italic ability word ("Landfall — ") is flavour; the rest is the trigger.
        ABILITY_WORD = /\A[A-Z][a-z]+(?: [a-z]+)* — /
        # Triggers whose event has `damage`, for "that many".
        DAMAGE_KINDS = %w[CombatDamageTrigger AttachedCreatureCombatDamageTrigger CreatureCombatDamageOnYourTurnTrigger KeywordCreatureCombatDamageTrigger NoncombatDamageToOpponentTrigger].freeze
        # Other triggers whose "that many" is a number on the event: "Whenever you attack with one or more creatures,
        # create that many ..." (Rabble Rousing) is the number of attackers.
        THAT_MANY = { "AttackWithManyTrigger" => "event.attacks.count" }.freeze
        # Triggers whose "that much" is an amount on the event.
        THAT_MUCH = { "EnergyGainedTrigger" => "event.amount", "LifeLossTrigger" => "event.life" }.freeze
        PERMANENT_EVENTS =%w[Events::CounterAddedToPermanent Events::CreatureDied Events::EnteredTheBattlefield].freeze
        ONCE_EACH_TURN =/ This ability triggers only once each turn\.?\z/
        KICKED = /\Aif (?:it|~) was kicked, /
        # "if it was kicked with its {G} kicker, ..." (a card with several kickers).
        KICKED_WITH_ITS = /\Aif (?:it|~) was kicked with its (?<cost>(?:\{[^}]+\})+) kicker, /
        # "When you cast ~, if {C} was spent to cast it, ...": the mana the spell was paid with
        # (`CastThisSpell#spent`).
        MANA_SPENT = /\Aif (?<mana>(?:\{[WUBRGC]\})+) (?<was>was|wasn't) spent to cast (?:it|~), /
        MANA_SYMBOL_COLORS = { "W" => :white, "U" => :blue, "B" => :black, "R" => :red, "G" => :green, "C" => :colorless }.freeze
        INTERVENING_IF = /\Aif (?<condition>[^,]+), (?<rest>.+)\z/

        # "Mobilize N" / "Mobilize X, where X is <count>" is a keyword for this attack trigger.
        SUPPORT = /\A(?<lead>When ~ enters), support (?<amount>[1-4])\.?\z/
        MOBILIZE =/\AMobilize (?<amount>\w+)(?<where>, where X is [^.]+)?\.?\z/

        def self.parse(line)
          text = line.sub(ABILITY_WORD, "")
          # "You may exert ~ as it attacks. When you do, ..." is an attack trigger that offers to exert (Hydra Trainer).
          text = "Whenever ~ attacks, you may exert ~. #{$~[:rest]}" if /\AYou may exert ~ as it attacks\. (?<rest>When you do, .+)\z/.match(text)
          if (m = MOBILIZE.match(text))
            text = "Whenever ~ mobilizes, create #{m[:amount]} tapped and attacking 1/1 red Warrior creature tokens#{m[:where]}. " \
                   "Sacrifice them at the beginning of the next end step."
          end
          # "When ~ enters, support 2." = a +1/+1 counter on each of up to two other target creatures.
          if (m = SUPPORT.match(text))
            words = { 1 => "one", 2 => "two", 3 => "three", 4 => "four" }
            text = "#{m[:lead]}, put a +1/+1 counter on each of up to #{words.fetch(m[:amount].to_i)} other target creatures."
          end
          KINDS.each do |kind|
            next unless (m = /\A#{kind.pattern}, (?<effects>.+)\z/.match(text))

            effects = m[:effects]
            # "Whenever another nontoken creature you control enters, it endures X": "it" is the creature that entered.
            effects = effects.gsub(/\bit endures\b/, "that creature endures") if kind.name == "NontokenCreatureEntersTrigger"
            # "When ~ enters, it explores." / "Whenever a creature you control enters, it explores.": "it" opens the
            # effects, so it can't be an earlier target; it is ~, or the creature that entered (`event.permanent`).
            if effects.match?(/\A(?:it|that creature) explores\b/)
              if %w[CreatureEntersTrigger AnyCreatureEntersTrigger NontokenCreatureEntersTrigger].include?(kind.name)
                effects = effects.sub(/\A(?:it|that creature) explores/, "the entering creature explores")
              elsif text.match?(/\A#{WHEN} ~ /)
                effects = effects.sub(/\Ait explores/, "~ explores")
              end
            end
            # "Whenever ~ deals combat damage to a player, put a +1/+1 counter on it": "it" is ~ (no target).
            effects = effects.gsub(/\bon it\b/, "on ~") if %w[CombatDamageTrigger AttacksTrigger].include?(kind.name) && (!effects.include?("target") || effects.match?(/\Aput [^.]* on it\. When you do,/))
            # "Whenever ~ attacks, you may pay {E}{E}. If you do, it gains first strike": "it" is ~ (no target).
            effects = effects.gsub(/\bit (gains?|gets?) /, '~ \1 ') if %w[AttacksTrigger AttacksWhileTrigger EntersTrigger CountersPutOnThisTrigger].include?(kind.name) && !effects.include?("target")
            # "Whenever a creature you control attacks alone, it gets +1/+1 ...": "it" is the lone attacker (`event.attacks.first`).
            effects = effects.gsub(/\bit (gains?|gets?) /, 'the attacking creature \1 ') if kind.name == "CreatureAttacksAloneTrigger" && !effects.include?("target")
            # "... target artifact or enchantment that player controls": the player damaged is the opponent (two-player games only).
            effects = effects.gsub("that player controls", "an opponent controls") if kind.name == "CombatDamageTrigger"
            # "... put a +1/+1 counter on that creature": the creature that entered (`event.permanent`).
            effects = effects.gsub(/\bon that creature\b/, "on the entering creature") if %w[CreatureEntersTrigger NontokenCreatureEntersTrigger QualifiedCreatureEntersTrigger].include?(kind.name)
            # "Whenever enchanted creature attacks, put a +1/+1 counter on it. Then if it has three or more ..." (Ordeal
            # of Nylea): "it" is the enchanted/equipped creature.
            if kind.name == "AttachedCreatureAttacksTrigger" && !effects.include?("target")
              attached = "#{text[/\A#{WHEN} (enchanted|equipped) creature/, 1]} creature"
              effects = effects.gsub(/\bput ([^.]+?) on it\b/, "put \\1 on #{attached}").gsub(/\bif it has\b/, "if #{attached} has")
            end
            # "... put that many +1/+1 counters on it": the creature that dealt the damage (`event.source`).
            effects = effects.gsub(/\bon it\b/, "on the damaging creature") if kind.name == "CreatureCombatDamageOnYourTurnTrigger"
            condition =kind.condition.respond_to?(:call) ? kind.condition.call(m) : kind.condition
            # A condition lambda answers false for a clause it can't render (an unknown "while ...").
            return if condition == false
            # "When ~ enters, if it was kicked, ..." (kicker).
            if kind.name == "EntersTrigger" && (kicked = KICKED.match(effects))
              effects = kicked.post_match
              condition = [condition, "actor.kicked?"].compact.join(" && ")
            elsif kind.name == "CastTrigger" && (kicked = KICKED.match(effects))
              # "When you cast ~, if it was kicked, ...": the kicker was paid as part of casting.
              effects = kicked.post_match
              condition = "spell.kicker_cost.paid?"
            elsif kind.name == "CastTrigger" && (kicked = KICKED_WITH_ITS.match(effects))
              effects = kicked.post_match
              condition = "spell.kicker_cost.paid_with?(#{ManaCost.parse(kicked[:cost]).to_h.inspect})"
            elsif kind.name == "EntersTrigger" && (spent = MANA_SPENT.match(effects)) && spent[:was] == "was"
              # "When ~ enters, if {W}{W} was spent to cast it, ...": the permanent remembers the mana it was cast with.
              effects = spent.post_match
              needed = spent[:mana].scan(/[WUBRGC]/).tally.map { |symbol, n| "actor.mana_spent?(#{MANA_SYMBOL_COLORS.fetch(symbol).inspect}, #{n})" }.join(" && ")
              condition = [condition, needed].compact.join(" && ")
            elsif kind.name == "CastTrigger" && (spent = MANA_SPENT.match(effects))
              effects = spent.post_match
              needed = spent[:mana].scan(/[WUBRGC]/).tally.map { |symbol, n| "spent(#{MANA_SYMBOL_COLORS.fetch(symbol).inspect}) >= #{n}" }.join(" && ")
              condition = spent[:was] == "was" ? needed : "!(#{needed})"
            end

            # "At the beginning of your upkeep, if you have 5 or less life, ..." (rule 603.4,
            # checked when it triggers only; it should also be rechecked on resolution).
            if (intervening = INTERVENING_IF.match(effects)) && (ruby = Condition.parse(intervening[:condition]))
              effects = intervening[:rest]
              condition = [condition || "super", "(#{ruby.gsub(/\bsource\b/, 'actor')})"].join(" && ")
            end

            # "... This ability triggers only once each turn."
            if effects.sub!(ONCE_EACH_TURN, "")
              # OncePerTurn keys on `event.permanent`, so only events that carry one.
              return unless kind.base == "TriggeredAbility" && PERMANENT_EVENTS.include?(kind.event)

              kind = kind.with(base: "TriggeredAbility::OncePerTurn")
            end

            # "put that many incubation counters on it" / "you draw that many cards": the damage dealt.
            if (DAMAGE_KINDS.include?(kind.name) || THAT_MANY.key?(kind.name)) && effects.match?(/\bthat many\b/)
              effect_list = Number.with_x(THAT_MANY.fetch(kind.name, "event.damage")) { EffectList.parse(effects.gsub(/\bthat many\b/, "X")) } or return
              return new(kind:, condition:, effect_list:)
            end

            # "~ deals that much damage to any target": the energy gained / the life lost.
            if (that_much = THAT_MUCH[kind.name]) && effects.match?(/\bthat much\b/)
              effect_list = Number.with_x(that_much) { EffectList.parse(effects.gsub(/\bthat much\b/, "X")) } or return
              return new(kind:, condition:, effect_list:)
            end

            # "When ~ enters, it explores X times." (Jadelight Spelunker): the X paid to cast it.
            if kind.name == "EntersTrigger" && effects.match?(/\A~ explores X times\.?\z/)
              effect_list = Number.with_x("actor.x_value.to_i") { EffectList.parse(effects) } or return
              return new(kind:, condition:, effect_list:)
            end

            effect_list = EffectList.parse(effects) or return
            return new(kind:, condition:, effect_list:)
          end
          nil
        rescue RuntimeError => e
          raise unless e.message.start_with?("Unknown counter type")
        end

        # "When ~ enters or attacks" / "enters or dies" are two triggers with the same effects.
        SPLIT_KINDS = { ENTERS_OR_ATTACKS => "AttacksTrigger", ENTERS_OR_DIES => "DiesTrigger", ENTERS_OR_TRANSFORMS => "TransformedTrigger",
                       ENTERS_OR_TAPPED => "BecomesTappedTrigger", CAST_AND_ATTACKS => "AttacksTrigger", CAST_AND_DIES => "DiesTrigger", CAST_OR_CYCLE => CYCLED,
                       ENTERS_AND_THIRD_DRAW => "ThirdCardDrawTrigger", ENTERS_AND_BIG_CAST => "BigSpellCastTrigger",
                       SCRY_OR_SURVEIL => "SurveilTrigger" }.freeze
        SPLIT_FIRST = { CAST_AND_ATTACKS => "CastTrigger", CAST_AND_DIES => "CastTrigger", CAST_OR_CYCLE => "CastTrigger",
                        SCRY_OR_SURVEIL => "ScryTrigger" }.freeze

        def self.merge(rules)
          rules.flat_map do |rule|
            second = SPLIT_KINDS[rule.kind.name]
            next [rule] unless second

            [rule.with(kind: kind_named(SPLIT_FIRST.fetch(rule.kind.name, "EntersTrigger"))),rule.with(kind: kind_named(second), condition: kind_named(second).condition)]
          end
        end

        def self.kind_named(name) = KINDS.find { _1.name == name }

        def kinds = kind.kinds
        def hook = kind.hook
        def class_base_name = kind.name
        def handled_event = kind.event

        # An effect that moves the card out of the graveyard (ReturnThisFromGraveyard) makes this a graveyard trigger.
        def works_from_graveyard?
          return true if kind.name == CYCLED

          effect_list.effects.flat_map { _1.respond_to?(:all_effects) ? _1.all_effects : [_1] }
                     .any? { _1.respond_to?(:works_from_graveyard?) && _1.works_from_graveyard? }
        end

        def class_source(name)
          body = []
          if works_from_graveyard?
            # A trigger that moves its own card out of the graveyard fires only from there (Card#receive_event).
            body << "def self.works_from_graveyard? = true\n"
            body << "def should_perform?\n  actor.zone&.graveyard?#{" && (#{condition})" if condition}\nend\n"
          elsif condition
            body << "def should_perform?\n  #{condition}\nend\n"
          end
          body << effect_list.trigger_source
          "class #{name} < #{kind.base}\n#{body.join("\n").gsub(/^(?=.)/, '  ')}end\n"
        end
      end
    end
  end
end
