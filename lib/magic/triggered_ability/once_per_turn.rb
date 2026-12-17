module Magic
  class TriggeredAbility
    # A plain triggered ability that "triggers only once each turn". See `TriggersOnceEachTurn`; include that module
    # directly in a trigger built on another base (`EnterTheBattlefield`, `SpellCast`, ...).
    class OncePerTurn < TriggeredAbility
      include TriggersOnceEachTurn
    end
  end
end
