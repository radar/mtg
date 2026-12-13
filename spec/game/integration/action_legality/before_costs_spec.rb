# frozen_string_literal: true

require "spec_helper"

# `Action#check_proposal!`: what doesn't depend on payment is checked before the cost block runs, so an action
# that was never legal leaves the mana pool and the player's lands alone.
RSpec.describe Magic::Game, "action legality -- checked before costs are paid" do
  include_context "two player game"

  it "rejects a sorcery-speed spell on the opponent's turn without tapping lands or spending mana" do
    forests = 2.times.map { ResolvePermanent("Forest", owner: p1) }
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    go_to_main_phase_for!(p2)

    expect do
      p1.cast(card: bears) do |action|
        forests.each { |forest| p1.activate_ability(ability: forest.activated_abilities.first) }
        action.pay_mana(generic: { green: 1 }, green: 1)
      end
    end.to raise_error(Magic::IllegalAction, /sorcery speed/)

    expect(forests).to all(be_untapped)
    expect(p1.mana_pool.values.sum).to eq(0)
    expect(bears.zone).to be_hand
  end

  it "leaves floating mana in the pool when the spell can't be cast" do
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    go_to_main_phase_for!(p2)
    p1.add_mana(green: 2)

    expect { p1.cast(card: bears) { |action| action.pay_mana(generic: { green: 1 }, green: 1) } }
      .to raise_error(Magic::IllegalAction, /sorcery speed/)

    expect(p1.mana_pool[:green]).to eq(2)
  end

  it "rejects an ability activated by a player who doesn't control its source before anything is paid" do
    dragon = ResolvePermanent("Shivan Dragon", owner: p1)
    p2.add_mana(red: 1)

    expect { p2.activate_ability(ability: dragon.activated_abilities.first) { |action| action.pay_mana(red: 1) } }
      .to raise_error(Magic::IllegalAction, /does not control/)

    expect(p2.mana_pool[:red]).to eq(1)
  end

  it "doesn't pay a cycling cost for a card that isn't in hand" do
    spray = Card("Spark Spray", owner: p1)
    p1.graveyard.add(spray)
    p1.add_mana(red: 1)

    expect { p1.cycle(card: spray) { |action| action.pay_mana(red: 1) } }
      .to raise_error(Magic::IllegalAction, /not in hand/)

    expect(p1.mana_pool[:red]).to eq(1)
  end

  it "still checks what depends on payment afterwards" do
    go_to_main_phase!
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    p1.add_mana(green: 2)

    action = p1.prepare_cast(card: bears)
    expect(action.proposal_illegal_reason).to be_nil
    expect(action.illegal_reason).to be_nil
  end
end
