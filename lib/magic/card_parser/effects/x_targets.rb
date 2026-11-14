# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "{X}, {T}: Tap X target lands." (Mishra's Helix) / "Untap X target lands." (Candelabra of Tawnos) / "Destroy X
      # target lands." (Orcish Settlers) / "Return X target creatures to their owners' hands." (Alexi, Zephyr Mage).
      # Only for an activated ability's X (`Number.with_x("value_for_x")`, Rules::ActivatedAbility): the ability
      # defines `targets_equal_x?`, so `Actions::ActivateAbility#targeting` takes exactly X different targets, and
      # `resolve!(targets:)` acts on each.
      class XTargets < Data.define(:verb, :reference)
        include Effect

        LINE = /\A(?<verb>Tap|Untap|Destroy|Return) X target (?<kind>(?:noncreature )?(?:creature|artifact|land|permanent))s(?<controller> you control| an opponent controls)?(?<bounce> to their owners' hands)?\.?\z/

        CALLS = { "Tap" => "tap_permanent _1", "Untap" => "_1.untap!", "Destroy" => "destroy _1", "Return" => "bounce _1" }.freeze

        def self.parse(text)
          return unless (m = LINE.match(text))
          return unless Number.x_bound? && Number.parse("X") == "value_for_x"
          return unless (m[:verb] == "Return") == !m[:bounce].nil?

          reference = PermanentTarget::PATTERN.match("target #{m[:kind]}#{m[:controller]}")
          new(verb: m[:verb], reference:) if reference
        end

        def target_choices = PermanentTarget.choices(reference)
        def x_targets? = true
        def resolve_call = "targets.each { #{CALLS.fetch(verb)} }"
      end
    end
  end
end
