# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "When ~ dies, if it had a -1/-1 counter on it, return it to the battlefield under its owner's control and it loses all abilities." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Wretched Returner {2}{B}
      Creature — Goblin
      Flying
      When ~ dies, if it had a -1/-1 counter on it, return it to the battlefield under its owner's control and it loses all abilities.
      3/3
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:returner) { ResolvePermanent("Parsed Wretched Returner", owner: p1) }

  def on_battlefield = p1.creatures.select { _1.name == "Parsed Wretched Returner" }

  it "returns to the battlefield without its abilities when it died with a -1/-1 counter" do
    returner.add_counter(Magic::Counters::Minus1Minus1)
    returner.destroy!
    game.settle!

    expect(on_battlefield.size).to eq(1)
    expect(on_battlefield.first).not_to have_keyword(:flying)
    expect(on_battlefield.first.counters.of_type(Magic::Counters::Minus1Minus1)).to be_empty
    expect(p1.graveyard.cards.map(&:name)).not_to include("Parsed Wretched Returner")
  end

  it "stays in the graveyard when it died without a -1/-1 counter" do
    returner.destroy!
    game.settle!

    expect(on_battlefield).to be_empty
    expect(p1.graveyard.cards.map(&:name)).to include("Parsed Wretched Returner")
  end
end
