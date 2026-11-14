# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Powerstone do
  include_context "two player game"
  before { go_to_main_phase! }

  let!(:powerstone) do
    ResolvePermanent("Grizzly Bears", owner: p1).create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Powerstone").first
  end

  def tap_for_mana = p1.activate_ability(ability: powerstone.activated_abilities.first)

  it "is an artifact Powerstone token" do
    expect(powerstone).to be_token
    expect(powerstone.type?("Artifact")).to eq(true)
    expect(powerstone.type?("Powerstone")).to eq(true)
  end

  it "taps for {C}" do
    tap_for_mana
    expect(powerstone).to be_tapped
    expect(p1.restricted_mana.map(&:color)).to eq([:colorless])
  end

  it "can pay for an artifact spell" do
    tap_for_mana
    sol_ring = Card("Sol Ring", owner: p1)
    p1.hand.add(sol_ring)

    expect { p1.cast(card: sol_ring) { |a| a.pay_mana(generic: { colorless: 1 }) } }.not_to raise_error
  end

  it "can't pay for a nonartifact spell" do
    tap_for_mana
    bears = Card("Grizzly Bears", owner: p1)
    p1.hand.add(bears)
    p1.add_mana(green: 1)

    expect { p1.cast(card: bears) { |a| a.pay_mana(generic: { colorless: 1 }, green: 1) } }.to raise_error(StandardError)
  end

  it "can pay for an activated ability" do
    tap_for_mana
    p1.add_mana(blue: 1)
    p1.permanents.by_name("Grizzly Bears").first.create_token(token: Magic::Tokens::Clue)
    game.settle!
    clue = p1.permanents.by_name("Clue").first

    expect do
      p1.activate_ability(ability: clue.activated_abilities.first) { _1.pay_mana(generic: { colorless: 1, blue: 1 }) }
      game.stack.resolve!
    end.to change { p1.hand.count }.by(1)
  end
end
