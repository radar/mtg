# frozen_string_literal: true

module Magic
  class CardParser
    module Effects
      # "it deals 4 damage to any target and 3 damage to each of up to two other targets." (Drakuseth, Maw of Flames'
      # attack trigger). One `DamageTargetsChoice` picks one to three different targets
      # (`game.resolve_choice!(targets: [first, *others])`): the first takes the larger amount, the rest the smaller.
      # It adds its own choice, so it works in triggered abilities without the multi-target spell machinery.
      class DealDamageToTargetAndUpToOthers < Data.define(:first, :rest, :others)
        include Effect

        COUNTS = { "one" => 1, "two" => 2, "three" => 3 }.freeze
        LINE = /\A(?:~|It) deals (?<first>\d+|\w+) damage to any target and (?<rest>\d+|\w+) damage to each of up to (?<others>one|two|three) other targets?\.?\z/i

        def self.parse(text)
          return unless (m = LINE.match(text))

          new(first: Number.parse(m[:first]), rest: Number.parse(m[:rest]), others: COUNTS.fetch(m[:others].downcase))
        end

        def definitions
          <<~RUBY
            class DamageTargetsChoice < Magic::Choice::Targeted
              def choices = game.any_target

              def choice_amount = 1..#{others + 1}

              def single_target? = false

              # The first target takes #{first} damage; each other one takes #{rest}.
              def resolve!(targets:)
                targets = Array(targets)
                raise ArgumentError, "choose 1 to #{others + 1} different targets" unless targets.size.between?(1, #{others + 1}) && targets.uniq.size == targets.size
                raise ArgumentError, "not a legal target" unless targets.all? { choices.include?(_1) }

                first, *others = targets
                deal_damage #{first}, to: first
                others.each { deal_damage #{rest}, to: _1 }
              end
            end
          RUBY
        end

        def resolve_call = "game.choices.add(DamageTargetsChoice.new(actor: #{THIS}))"
      end
    end
  end
end
