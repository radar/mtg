# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Enchant creature", "Enchant creature you control", "Enchant land", "Enchant player",
      # "Enchant permanent", "Enchant artifact or creature", "Enchant planeswalker"
      # "Enchant modified creature" only offers creatures with counters, equipment or auras.
      class Enchant < Data.define(:kind, :you_control, :modified)
        include Rule

        LINE = /\AEnchant (?<modified>modified )?(?<kind>creature|land|artifact|enchantment|planeswalker|player|permanent|artifact or creature) ?(?<yours>you control)?\z/i
        COLLECTIONS = { "Creature" => "creatures", "Land" => "lands", "Artifact" => "artifacts", "Enchantment" => "enchantments",
                        "Planeswalker" => "planeswalkers" }.freeze

        def initialize(kind:, you_control:, modified: false) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(kind: m[:kind].downcase.capitalize, you_control: !m[:yours].nil?, modified: !m[:modified].nil?)
        end

        def body_source
          case kind
          when "Player" then return "enchant :player\n\ndef target_choices\n  game.players\nend\n"
          when "Permanent" then return "enchant :permanent\n\ndef target_choices\n  battlefield.permanents\nend\n"
          when "Artifact or creature"
            return <<~RUBY
              def can_enchant?(host, aura:)
                host.respond_to?(:type?) && (host.type?("Artifact") || host.type?("Creature"))
              end

              def target_choices
                (battlefield.artifacts + battlefield.creatures).uniq
              end
            RUBY
          end

          scope = you_control ? "battlefield.controlled_by(controller)" : "battlefield"
          option = you_control ? ", you_control: true" : ""
          filter = modified ? ".select(&:modified?)" : ""
          <<~RUBY
            enchant #{kind.inspect}#{option}

            def target_choices
              #{scope}.#{COLLECTIONS.fetch(kind)}#{filter}
            end
          RUBY
        end
      end
    end
  end
end
