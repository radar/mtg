require "spec_helper"

RSpec.describe "Mana at step and phase boundaries (500.5)" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }
  before { go_to_main_phase! }

  it "keeps mana through a pass and resolution, then clears every player's pools" do
    p1.add_mana(red: 2)
    p2.add_mana(blue: 1)
    p2.add_mana(green: 2, restriction: Magic::ManaRestriction::CreatureSpells.new)
    p1.cast(card: Card("Lightning Bolt")) { _1.pay_mana(red: 1).targeting(p2) }
    game.pass_priority!
    expect(p1.mana_pool[:red]).to eq(1)
    game.pass_priority!
    expect(p1.mana_pool[:red]).to eq(1)
    expect(p2.spendable_mana_for(Card("Grizzly Bears"))).to eq(blue: 1, green: 2)
    2.times { game.pass_priority! }
    expect(p1.mana_pool).to be_empty
    expect(p2.spendable_mana_for(Card("Grizzly Bears"))).to be_empty
  end

  it "keeps only the units granted until end of turn and never restores spent mana" do
    p1.add_mana_until_end_of_turn(red: 2, green: 1)
    p1.add_mana(red: 1, blue: 1)
    current_turn.beginning_of_combat!
    expect(p1.mana_pool).to eq(red: 2, green: 1)
    p1.pay_mana(red: 1)
    p1.add_mana(red: 3)
    current_turn.declare_attackers!
    expect(p1.mana_pool).to eq(red: 1, green: 1)
    current_turn.end!
    current_turn.cleanup!
    game.next_turn
    expect(p1.mana_pool).to be_empty
  end

  it "lets the player spend retained mana before identical ordinary mana" do
    p1.agent = Magic::Agent.new
    expect(p1.agent).to receive(:choose_mana_units).and_return([:retained])
    p1.add_mana_until_end_of_turn(red: 1)
    p1.add_mana(red: 1)
    p1.pay_mana(red: 1)
    current_turn.beginning_of_combat!
    expect(p1.mana_pool).to be_empty
  end

  it "retains restricted red mana without removing its spending restriction" do
    keeper = ResolvePermanent("Ashling Flame Dancer")
    p1.add_mana(red: 1, blue: 2)
    p1.add_mana(red: 1, restriction: Magic::ManaRestriction::CreatureSpells.new)
    current_turn.beginning_of_combat!
    expect(p1.mana_pool).to eq(red: 1)
    expect(p1.spendable_mana_for(Card("Grizzly Bears"))).to eq(red: 2)
    keeper.destroy!
    current_turn.declare_attackers!
    expect(p1.spendable_mana_for(Card("Grizzly Bears"))).to be_empty
  end
end
