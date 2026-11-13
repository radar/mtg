# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::OtherTypeEntersWithCounters do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Font Giada {1}{W}\nLegendary Creature — Angel\nFlying, vigilance\n" \
      "Each other Angel you control enters with an additional +1/+1 counter on it for each Angel you already control.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "gives each other Angel a counter per Angel already there, and nothing to others, until it leaves" do
    giada = ResolvePermanent("Parsed Font Giada", owner: p1)
    expect(giada.counters.count).to eq(0)

    first = ResolvePermanent("Serra Angel", owner: p1)
    second = ResolvePermanent("Serra Angel", owner: p1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    opposing = ResolvePermanent("Serra Angel", owner: p2)

    expect(first.counters.count).to eq(1)
    expect(second.counters.count).to eq(2)
    expect(bears.counters.count).to eq(0)
    expect(opposing.counters.count).to eq(0)

    giada.destroy!
    game.settle!

    expect(ResolvePermanent("Serra Angel", owner: p1).counters.count).to eq(0)
  end
end
