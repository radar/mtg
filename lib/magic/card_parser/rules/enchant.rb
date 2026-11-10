# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Enchant creature", "Enchant creature you control", "Enchant land"
      # "Enchant modified creature" only offers creatures with counters, equipment or auras.
      class Enchant < Data.define(:kind, :you_control, :modified)
        include Rule

        LINE = /\AEnchant (?<modified>modified )?(?<kind>creature|land|artifact) ?(?<yours>you control)?\z/i
        COLLECTIONS = { "Creature" => "creatures", "Land" => "lands", "Artifact" => "artifacts" }.freeze

        def initialize(kind:, you_control:, modified: false) = super

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(kind: m[:kind].capitalize, you_control: !m[:yours].nil?, modified: !m[:modified].nil?)
        end

        def body_source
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
