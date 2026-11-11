# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # A static prevention of combat or noncombat damage, read by `Effects::TargetedEffect#damage_prevented?`:
      #
      # "Prevent all combat damage that would be dealt to and dealt by ~." (Fog Bank)
      # "Prevent all noncombat damage that would be dealt to other creatures you control." (Crystal Barricade)
      #
      # "dealt to" -> `prevents_<kind>_damage_to?(target)`, "dealt by" -> `prevents_<kind>_damage_from?(source)`.
      class StaticDamagePrevention < Data.define(:kind, :to, :by, :subject)
        include Rule

        SUBJECTS = {
          "~" => "%s == @source",
          "creatures you control" => "%s.is_a?(Permanent) && %s.creature? && %s.controller == controller",
          "other creatures you control" => "%s.is_a?(Permanent) && %s != @source && %s.creature? && %s.controller == controller",
        }.freeze

        LINE = /\APrevent all (?<kind>combat|noncombat) damage that would be dealt (?<dir>to and dealt by|to|by) (?<subject>~|(?:other )?creatures you control)\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          new(kind: m[:kind], to: m[:dir].start_with?("to"), by: m[:dir].end_with?("by"), subject: m[:subject])
        end

        def kinds = PERMANENT_KINDS
        def hook = :static_abilities
        def class_base_name = "#{kind.capitalize}DamagePrevention"

        def class_source(name)
          methods = []
          methods << "  def prevents_#{kind}_damage_to?(target) = #{check('target')}" if to
          methods << "  def prevents_#{kind}_damage_from?(damage_source) = #{check('damage_source')}" if by
          "class #{name} < StaticAbility\n#{methods.join("\n")}\nend\n"
        end

        private

        def check(var) = SUBJECTS.fetch(subject).gsub("%s", var)
      end
    end
  end
end
