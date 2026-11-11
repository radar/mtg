# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # Equipped creature has "{1}, {T}, Tap ~: Put a bait counter on ~." (Fishing Pole): a `GrantActivatedAbilities`
      # static handing the equipped creature an activated ability. Inside the quotes `~` is the Equipment: "Tap ~" is
      # a `Costs::TapPermanent` of it, and the effects act on it (`equipment`, the ability's `this`). With several
      # copies of the Equipment attached, each granted ability uses the first untapped one.
      class EquippedCreatureHasAbility < Data.define(:costs, :effect_list)
        include Rule

        LINE = /\AEquipped creature has "(?<costs>[^":]+), Tap ~: (?<effects>[^"]+)"\.?\z/

        def self.parse(line)
          return unless (m = LINE.match(line))

          # The other costs and the effects, read as a plain activated ability of ~.
          ability = ActivatedAbility.parse("#{m[:costs]}: #{m[:effects]}") or return
          return if ability.sorcery_speed || ability.once_each_turn || ability.only_if || ability.once_ever || ability.less

          new(costs: ability.costs, effect_list: ability.effect_list)
        end

        def kinds = %i[equipment]
        def hook = :static_abilities
        def class_base_name = "GrantAbility"

        def class_source(name)
          body = effect_list.spell_source(this: "equipment")
          <<~RUBY
            class GrantedAbility < Magic::ActivatedAbility
              # The untapped Equipment (of this card) attached to the creature, remembered once found: it is tapped
              # to pay for the ability.
              def equipment
                card_class = Object.const_get(self.class.name.rpartition("::").first)
                @equipment ||= source.attachments.find { _1.card.is_a?(card_class) && _1.untapped? }
              end

              def costs
                @costs ||= [*Costs::Parser.parse(source:, costs: #{costs.inspect}), Costs::TapPermanent.new(equipment)]
              end

              def requirements_met? = !equipment.nil?

            #{body.gsub(/^(?=.)/, '  ')}end

            class #{name} < Abilities::Static::GrantActivatedAbilities
              def applies_to?(permanent) = permanent == @source.attached_to

              def granted_abilities = [GrantedAbility]
            end
          RUBY
        end
      end
    end
  end
end
