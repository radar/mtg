# frozen_string_literal: true

require "spec_helper"

# 614.12: "As this enters, choose ..." is part of the permanent entering. It is not a triggered ability, so it never
# uses the stack and no player can respond before the choice is made.
RSpec.describe "Choices made as a permanent enters (614.12)" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  def pass_round = game.players.size.times { game.pass_priority! }

  it "asks for Corrupted Shapeshifter's form while it resolves, with no trigger to respond to" do
    card = Card("Corrupted Shapeshifter", owner: p1)
    p1.hand.add(card)
    p1.add_mana(blue: 4)
    p1.cast(card:) { |a| a.pay_mana(generic: { blue: 3 }, blue: 1) }
    pass_round
    shifter = game.battlefield.creatures.find { _1.card == card }
    expect(game.choices.first).to be_a(Magic::Cards::CorruptedShapeshifter::FormChoice)
    expect(game.stack).to be_empty
    expect(game.pending_triggers).to be_empty
    game.resolve_choice!(form: :flier)
    expect([shifter.power, shifter.toughness]).to eq([3, 3])
  end

  it "has Valgavoth's Lair's color before anyone gets priority" do
    land = Card("Valgavoth's Lair", owner: p1)
    p1.hand.add(land)
    p1.play_land(land:)
    expect(game.choices.first).to be_a(Magic::Cards::ValgavothsLair::ColorChoice)
    expect(game.stack).to be_empty
    expect(game.pending_triggers).to be_empty
  end

  it "records Urza's Incubator's creature type without leaving a trigger behind" do
    incubator = ResolvePermanent("Urza's Incubator", owner: p1)
    game.resolve_choice!(creature_type: "Bear")
    expect(incubator.chosen_creature_type).to eq("Bear")
    expect(game.pending_triggers).to be_empty
  end
end
