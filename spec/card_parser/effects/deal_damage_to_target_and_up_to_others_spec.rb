# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever ~ attacks, it deals 4 damage to any target and 3 damage to each of up to two other targets." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Drakuseth {4}{R}{R}{R}\nLegendary Creature — Dragon\nFlying\n" \
      "Whenever Parsed Drakuseth attacks, it deals 4 damage to any target and 3 damage to each of up to two other targets.\n7/7\n"
  end

  before { load_card(text) }

  let!(:drakuseth) { ResolvePermanent("Parsed Drakuseth", owner: p1) }
  let!(:dreadmaw) { ResolvePermanent("Colossal Dreadmaw", owner: p2) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

  before do
    skip_to_combat!
    current_turn.declare_attackers!
    p1.declare_attacker(attacker: drakuseth, target: p2)
    current_turn.attackers_declared!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "deals 4 to the first target and 3 to each other" do
    game.resolve_choice!(targets: [p2, dreadmaw, bears])
    game.settle!
    expect(p2.life).to eq(16)
    expect(dreadmaw.damage).to eq(3)
    expect(bears.card.zone).to be_graveyard
  end

  it "may take just one target" do
    game.resolve_choice!(targets: [dreadmaw])
    expect(dreadmaw.damage).to eq(4)
    expect(p2.life).to eq(20)
  end

  it "rejects the same target twice" do
    expect { game.choices.last.resolve!(targets: [p2, p2]) }.to raise_error(ArgumentError)
  end
end
