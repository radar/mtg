# frozen_string_literal: true

module Magic
  class CardParser
    module Rules
      # "Eternalize {2}{G}{G}": {2}{G}{G}, exile this card from your graveyard: create a token that's a copy of it, except
      # it's a 4/4 black Zombie with no mana cost. Activate only as a sorcery.
      class Eternalize < Data.define(:cost)
        include Rule

        def self.parse(line)
          new(cost: $~[:cost]) if (m = /\AEternalize (?<cost>(?:\{[^}]+\})+)\z/i.match(line))
        end

        def kinds = %i[creature]
        def hook = :graveyard_abilities
        def class_base_name = "EternalizeAbility"

        def class_source(name)
          <<~RUBY
            class #{name} < Magic::ActivatedAbility
              costs #{"#{cost}, Exile {this}".inspect}

              activate_from_graveyard_as_sorcery

              def resolve!
                [*copy_as_token(source)].each do |token|
                  token.modify_base_power(4, until_eot: false)
                  token.modify_base_toughness(4, until_eot: false)
                  token.mana_cost_removed = true
                  token.change_colors!([:black], until_eot: false)
                  token.add_types(T::Creatures["Zombie"], until_eot: false)
                end
              end
            end
          RUBY
        end
      end
    end
  end
end
