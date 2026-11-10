module Magic
  class ActivatedAbility < Ability
    def self.costs(costs)
      define_method :costs do
        Costs::Parser.parse(source:, costs:)
      end
    end

    # "This ability costs {4}{B} less to activate if <condition>." Wrap the `costs` defined so far: when the block is
    # true, `reduction` (e.g. `generic: -4, black: -1`) is added to each mana cost. A value may be a lambda, run on the
    # ability ("for each other artifact you control": `generic: -> { -controller.artifacts.count }`).
    def self.costs_less(reduction, &condition)
      base = instance_method(:costs)
      define_method :costs do
        list = base.bind_call(self)
        if instance_exec(&condition)
          amounts = reduction.transform_values { _1.respond_to?(:call) ? instance_exec(&_1) : _1 }
          list.each { |cost| cost.adjusted_by(amounts) if cost.is_a?(Costs::Mana) }
        end
        list
      end
    end

    # "Activate only once each turn."
    def self.once_each_turn
      define_method(:once_each_turn?) { true }
    end

    # "Activate only once." (ever, per permanent: Mild-Mannered Librarian)
    def self.activate_only_once
      define_method(:once_ever?) { true }
    end

    # "Activate only as a sorcery."
    def self.activate_only_as_sorcery
      define_method(:requirements_met?) { game.can_cast_sorcery?(controller) }
    end

    # An ability a *card* has in its owner's graveyard ("Renew -- {2}{G}, Exile this card from
    # your graveyard: ... Activate only as a sorcery."; see Card#graveyard_abilities). Its
    # "Exile {this}" cost is paid before legality is checked, so the card may already be in exile.
    def self.activate_from_graveyard_as_sorcery
      define_method(:requirements_met?) do
        (source.zone&.graveyard? || source.zone&.exile?) && source.owner == controller && game.can_cast_sorcery?(controller)
      end
    end

    # As above, at instant speed (Eldrazi Ravager: "Sacrifice two Eldrazi: Return ~ from your graveyard to your hand.").
    def self.activate_from_graveyard
      define_method(:requirements_met?) do
        (source.zone&.graveyard? || source.zone&.exile?) && source.owner == controller
      end
    end

    def name
      self.class.name
    end

    def once_each_turn? = false

    def once_ever? = false

    # True when a once-each-turn ability of this source was already activated this turn, or a
    # once-ever one at all.
    def activation_limit_reached?
      (once_each_turn? && source.respond_to?(:activated_this_turn?) && source.activated_this_turn?(self.class)) ||
        (once_ever? && source.respond_to?(:activated_ever?) && source.activated_ever?(self.class))
    end

    # Conditions beyond costs that must hold to activate (e.g. "activate only as a sorcery").
    def requirements_met?
      true
    end

    def costs
      @costs || self.class::COSTS.dup
    end
  end
end
