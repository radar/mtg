# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A line of keywords: "Flying, first strike" => keywords :flying, :first_strike.
      #
      # Keywords with a value become their own DSL call:
      #
      #   Toxic 1 / Hexproof from blue        -> keywords Keywords::Toxic.new(1), ...
      #   Ward {2} / Ward—Pay 3 life          -> ward generic: 2 / ward life: 3
      #   Protection from red and from blue   -> protections [Protection.from_color(:red), ...]
      #   Kicker {1}{G}                       -> kicker_cost generic: 1, green: 1
      #   Flashback {2}{R}                    -> flashback Costs::Mana.new(generic: 2, red: 1)
      #   Harmonize {4}{R}                    -> harmonize Costs::Mana.new(generic: 4, red: 1)
      #   Cycling {2}                       -> cycling generic: 2
      #   Suspend 4—{U}                       -> suspend 4, { blue: 1 }
      #   Ninjutsu {1}{U}                     -> ninjutsu Costs::Mana.new(generic: 1, blue: 1)
      #   Convoke                             -> convoke
      class Keywords < Data.define(:keywords, :extras)
        include Rule

        KNOWN = %w[battle_cry changeling deathtouch defender devoid double_strike exalted fear first_strike flash flying haste hexproof horsemanship
                   indestructible infect intimidate lifelink menace partner persist prowess reach shadow shroud skulk split_second storm trample
                   undying vigilance wither].freeze
        LAND_TYPES = %w[Plains Island Swamp Mountain Forest].freeze
        # Keywords that can be granted ("has mentor") but whose printed form is its own rule or `keyword` case.
        GRANTABLE = %w[mentor afterlife].freeze
        COLORS = %w[white blue black red green].freeze
        CARD_TYPES = { "artifacts" => "Artifact", "creatures" => "Creature", "enchantments" => "Enchantment",
                       "instants" => "Instant", "sorceries" => "Sorcery", "planeswalkers" => "Planeswalker",
                       "lands" => "Land" }.freeze
        MANA = /(?:\{[^}]+\})+/

        def initialize(keywords:, extras: []) = super

        # "Ward—{3}, Pay 3 life." has a comma inside the one keyword.
        WARD_MANA_AND_LIFE = /\AWard[—-](?<cost>\{\d+\}), Pay (?<life>\d+) life\.?\z/i

        # "Escape—{R}{R}{W}{W}, Exile five other cards from your graveyard." also has a comma inside.
        ESCAPE = /\AEscape[—-](?<cost>#{MANA}), Exile (?<n>\w+) other cards from your graveyard\.?\z/i

        # "Escape—{2}{B}, Exile any number of other cards from your graveyard with four or more card types among them."
        ESCAPE_CARD_TYPES = /\AEscape[—-](?<cost>#{MANA}), Exile any number of other cards from your graveyard with (?<n>\w+) or more card types among them\.?\z/i

        # "Bestow—{R}, Collect evidence 6."
        BESTOW_COLLECT_EVIDENCE = /\ABestow[—-](?<cost>#{MANA}), Collect evidence (?<n>\d+)\.?\z/i
        BESTOW_FROM_GRAVEYARD = /\AYou may cast ~ from your graveyard using its bestow ability\.?\z/i

        # "Buyback {3}": the buyback cost is the card's optional `kicker_cost`, and `buyback` returns the spell to its
        # owner's hand as it resolves when that was paid (as hand-written `Reiterate`). Non-mana buyback costs
        # ("Buyback—Sacrifice a land.") aren't read: `Costs::Kicker` is a mana cost.
        BUYBACK = /\ABuyback (?<cost>#{MANA})\z/i

        def self.parse(line)
          if (m = BUYBACK.match(line))
            return new(keywords: [], extras: [Extra.new("kicker_cost #{cost_hash(m[:cost])}"), Extra.new("buyback")])
          end

          if (m = BESTOW_COLLECT_EVIDENCE.match(line))
            return new(keywords: [], extras: [Extra.new("bestow Costs::Mana.new(#{cost_hash(m[:cost])})"),
                                              Extra.new("bestow_collect_evidence #{m[:n]}")])
          end

          return new(keywords: [], extras: [Extra.new("bestow_from_graveyard")]) if BESTOW_FROM_GRAVEYARD.match?(line)

          if (m = ESCAPE_CARD_TYPES.match(line))
            types = Number.parse(m[:n])
            return new(keywords: [], extras: [Extra.new("escape Costs::Mana.new(#{cost_hash(m[:cost])}), card_types: #{types}")])
          end

          if (m = ESCAPE.match(line))
            exile = Number.parse(m[:n])
            return new(keywords: [], extras: [Extra.new("escape Costs::Mana.new(#{cost_hash(m[:cost])}), exile: #{exile}")])
          end

          if (m = WARD_MANA_AND_LIFE.match(line))
            return new(keywords: [], extras: [Extra.new("ward generic: #{ManaCost.parse(m[:cost])[:generic]}, life: #{m[:life]}")])
          end

          parsed = line.split(",").map { keyword(_1.strip) }
          return if parsed.any?(&:nil?)

          new(keywords: parsed.grep_v(Extra), extras: parsed.grep(Extra))
        end

        # One DSL call for a keyword that has a value (ward, protection, kicker...).
        Extra = Data.define(:dsl_line)

        # A keyword as a Symbol, a Ruby expression (String) for a keyword object, or an Extra.
        def self.keyword(text)
          simple = text.downcase.tr(" ", "_")
          return simple.to_sym if KNOWN.include?(simple)

          case text
          when /\A(?<land>#{LAND_TYPES.join('|')})walk\z/i
            "Keywords::Landwalk.new(#{LAND_TYPES.find { _1.casecmp?($~[:land]) }.inspect})"
          when /\APartner with (?<name>[^,]+)\z/i
            "Keywords::PartnerWith.new(#{$~[:name].inspect})"
          when /\AToxic (?<amount>\d+)\z/i
            "Keywords::Toxic.new(#{$~[:amount]})"
          when /\AHexproof from activated and triggered abilities\z/i
            "Keywords::HexproofFromAbilities.new"
          when /\AHexproof from each color\z/i
            COLORS.map { "Keywords::HexproofFrom.new(:#{_1})" }.join(", ")
          when /\AHexproof from (?<color>#{COLORS.join('|')})\z/i
            "Keywords::HexproofFrom.new(:#{$~[:color].downcase})"
          when /\AHexproof from (?<type>instants|sorceries)\z/i
            "Keywords::HexproofFromType.new(#{($~[:type].casecmp?('instants') ? 'Instant' : 'Sorcery').inspect})"
          when /\AWard (?<cost>\{\d+\})\z/i
            Extra.new("ward generic: #{ManaCost.parse($~[:cost])[:generic]}")
          when /\AWard[—-]Pay (?<life>\d+) life\.?\z/i
            Extra.new("ward life: #{$~[:life]}")
          when /\AWard[—-]Discard a card\.?\z/i
            Extra.new("ward discard: true")
          when /\AWard[—-]Sacrifice (?<n>an?|\w+) (?<nonland>nonland )?permanents?\.?\z/i
            amount = Number.parse($~[:n])
            Extra.new($~[:nonland] ? "ward sacrifice_nonland: #{amount}" : "ward sacrifice_any: #{amount}")
          when /\AWard[—-]Sacrifice an? (?<type>[A-Z]\w+)\.?\z/
            Extra.new("ward sacrifice: #{$~[:type].inspect}")
          when /\AProtection from (?<qualities>.+)\z/i
            protections($~[:qualities])
          when /\AKicker (?<cost>#{MANA})\z/i
            Extra.new("kicker_cost #{cost_hash($~[:cost])}")
          when %r{\AKicker (?<first>#{MANA}) and/or (?<second>#{MANA})\z}i
            # Two optional kickers, each payable on its own (`Costs::MultipleKickers`).
            Extra.new("multiple_kickers({ #{cost_hash($~[:first])} }, { #{cost_hash($~[:second])} })")
          when /\AEntwine (?<cost>#{MANA})\z/i
            Extra.new("entwine #{cost_hash($~[:cost])}")
          when /\AEscalate (?<cost>#{MANA})\z/i
            Extra.new("escalate #{cost_hash($~[:cost])}")
          when /\AFlashback (?<cost>#{MANA})\z/i
            Extra.new("flashback Costs::Mana.new(#{cost_hash($~[:cost])})")
          when /\AHarmonize (?<cost>#{MANA})\z/i
            Extra.new("harmonize Costs::Mana.new(#{cost_hash($~[:cost])})")
          when /\ASuspend (?<count>\d+)\s*[—-]\s*(?<cost>#{MANA})\z/i
            # `Card.suspend`: `Actions::Suspend` exiles it from hand, `Suspend::UpkeepTrigger` counts down and casts it.
            Extra.new("suspend #{$~[:count]}, { #{cost_hash($~[:cost])} }")
          when /\ANinjutsu (?<cost>#{MANA})\z/i
            # `Card.ninjutsu`: `Actions::Ninjutsu` (`player.ninjutsu(card:, attacker:)`). Commander ninjutsu isn't read: the
            # engine has no command zone to activate it from.
            Extra.new("ninjutsu Costs::Mana.new(#{cost_hash($~[:cost])})")
          when /\ACycling (?<cost>#{MANA})\z/i
            Extra.new("cycling #{cost_hash($~[:cost])}")
          when /\ABasic landcycling (?<cost>#{MANA})\z/i
            Extra.new("landcycling({ #{cost_hash($~[:cost])} })")
          when /\ABushido (?<amount>\d+)\z/i
            "Keywords::Bushido.new(#{$~[:amount]})"
          when /\AAnnihilator (?<amount>\d+)\z/i
            "Keywords::Annihilator.new(#{$~[:amount]})"
          when /\ABestow (?<cost>#{MANA})\z/i
            Extra.new("bestow Costs::Mana.new(#{cost_hash($~[:cost])})")
          when /\ACrew (?<amount>\d+)\z/i
            Extra.new("crew #{$~[:amount]}")
          when /\ARebound\z/i
            Extra.new("rebound")
          when /\AConvoke\z/i
            Extra.new("convoke")
          when /\AAfterlife 1\z/i
            :afterlife
          when /\AEvoke (?<cost>#{MANA})\z/i
            Extra.new("evoke #{$~[:cost].inspect}")
          when /\AOverload (?<cost>#{MANA})\z/i
            Extra.new("overload #{cost_hash($~[:cost])}")
          when /\APrototype (?<cost>#{MANA}) [—-] (?<power>\d+)\/(?<toughness>\d+)\z/i
            Extra.new("prototype cost: { #{cost_hash($~[:cost])} }, power: #{$~[:power]}, toughness: #{$~[:toughness]}")
          when /\AReplicate (?<cost>#{MANA})\z/i
            Extra.new("replicate_mana #{cost_hash($~[:cost])}")
          when /\AReplicate[—-]Pay (?<energy>(?:\{E\})+)\.?\z/i
            Extra.new("replicate_energy #{$~[:energy].scan('{E}').size}")
          end
        end

        # "red", "red and from blue", "multicolored", "creatures" -> a protections call, or nil.
        def self.protections(text)
          protections = text.split(/\s+and from\s+/i).map do |quality|
            quality = quality.downcase
            if quality == "everything"
              "Protection.new(condition: -> (_) { true })"
            elsif COLORS.include?(quality)
              "Protection.from_color(:#{quality})"
            elsif quality == "spells"
              "Protection.from_spells"
            elsif quality == "permanents that were cast this turn"
              "Protection.new(condition: -> (card) { card.respond_to?(:cast_this_turn?) && card.cast_this_turn? })"
            elsif quality == "multicolored"
              "Protection.new(condition: -> (card) { card.multi_colored? })"
            elsif (type = CARD_TYPES[quality])
              "Protection.new(condition: -> (card) { card.type?(#{type.inspect}) })"
            end
          end
          Extra.new("protections [#{protections.join(', ')}]") if protections.none?(&:nil?)
        end

        def self.cost_hash(cost) = ManaCost.parse(cost).map { |color, amount| "#{color}: #{amount}" }.join(", ")

        # "flying", "flying and first strike", "flying, trample, and haste" =>
        # [:flying, ...], or nil unless every word is a known keyword.
        def self.phrase(text)
          words = text.split(/,\s*(?:and\s+)?|\s+and\s+/).map { _1.strip.downcase.sub(/\Aafterlife 1\z/, "afterlife").tr(" ", "_") }
          words.map(&:to_sym) if words.any? && words.all? { KNOWN.include?(_1) || GRANTABLE.include?(_1) }
        end

        def self.merge(rules)
          return [] if rules.empty?

          extras = rules.flat_map(&:extras)
          %w[ward protections kicker_cost flashback escape harmonize cycling bestow evoke overload replicate_mana replicate_energy prototype suspend ninjutsu].each do |call|
            raise UnsupportedCard, "more than one #{call}" if extras.count { _1.dsl_line.start_with?("#{call} ") } > 1
          end
          [new(keywords: rules.flat_map(&:keywords), extras:)]
        end

        def dsl_lines
          lines = keywords.empty? ? [] : ["keywords #{keywords.map { _1.is_a?(Symbol) ? _1.inspect : _1 }.join(', ')}"]
          lines + extras.map(&:dsl_line)
        end
      end
    end
  end
end
