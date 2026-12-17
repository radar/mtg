require "spec_helper"

RSpec.describe Magic::Cards::Meteorite do
  include_context "two player game"

  let(:card) { Card("Meteorite") }

  it "deals 2 damage to any target" do
    cast_and_resolve(card: card)

    game.tick!
    # "any target" is announced as the trigger goes on the stack (603.3d).
    expect(game.choices.last).to be_a(Magic::Choice::TriggerTarget)

    game.resolve_choice!(target: p2)
    game.settle!

    expect(p2.life).to eq(18)
  end

  context "mana ability" do
    subject { ResolvePermanent("Meteorite") }
    let(:mana_ability) { subject.activated_abilities.first }

    it "lets player choose which mana" do
      p1.activate_ability(ability: mana_ability) do
        _1.choose(:green)
      end

      expect(p1.mana_pool[:green]).to eq(1)
    end
  end
end
