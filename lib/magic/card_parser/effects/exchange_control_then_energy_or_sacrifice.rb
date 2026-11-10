# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "Exchange control of ~ and target creature an opponent controls. If you do, you get {E}{E}{E}{E}, then sacrifice
      # that creature unless you pay an amount of {E} equal to its mana value." (Volatile Stormdrake). The two sentences
      # are one effect (`SPAN` keeps them together in EffectList). If ~ has left the battlefield nothing is exchanged and
      # no energy is gained. Accepting the choice pays the energy; with too little energy the creature is sacrificed
      # at once.
      class ExchangeControlThenEnergyOrSacrifice < Data.define(:energy)
        include Effect

        SPAN = /Exchange control of ~ and target creature an opponent controls\. If you do, you get (?<energy>(?:\{E\})+), then sacrifice that creature unless you pay an amount of \{E\} equal to its mana value\./i
        LINE = /\A#{SPAN}\z/

        def self.parse(text)
          new(energy: $~[:energy].scan("{E}").size) if LINE.match(text)
        end

        def target_choices = "game.battlefield.creatures.select { _1.controller != controller }"

        def resolve_call
          <<~RUBY.chomp
            if game.battlefield.permanents.include?(#{THIS})
              mine = #{THIS}.controller
              #{THIS}.controller = target.controller
              target.controller = mine
              gain_energy #{energy}, to: mine
              choice = Magic::Choice::PayEnergyOrSacrifice.new(actor: target)
              choice.can_pay? ? game.choices.add(choice) : target.sacrifice!
            end
          RUBY
        end
      end
    end
  end
end
