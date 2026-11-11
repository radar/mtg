# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever one or more +1/+1 counters are put on another non-Hydra creature you control, put a +1/+1 counter on ~." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Wildwood Scourge {X}{G}\nCreature — Hydra\nThis creature enters with X +1/+1 counters on it.\n" \
      "Whenever one or more +1/+1 counters are put on another non-Hydra creature you control, put a +1/+1 counter on this creature.\n0/0\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  # A 0/0: cast it with X = 2 so it survives.
  def cast_scourge!
    p1.add_mana(green: 3)
    p1.cast(card: Card("Parsed Wildwood Scourge", owner: p1), value_for_x: 2) { |a| a.pay_mana(x: { green: 2 }, green: 1) }
    game.stack.resolve!
    game.settle!
    p1.creatures.select { _1.name == "Parsed Wildwood Scourge" }.last
  end

  let!(:scourge) { cast_scourge! }

  def counters(permanent = scourge) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "grows by one when counters are put on another creature you control, however many" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    bears.add_counter(Magic::Counters::Plus1Plus1, amount: 3)
    game.settle!
    expect(counters(bears)).to eq(3)
    expect(counters).to eq(3)
  end

  it "ignores Hydras, opponents' creatures, other counter types and itself" do
    hydra = ResolvePermanent("Nyxborn Hydra", owner: p1)
    hydra.add_counter(Magic::Counters::Plus1Plus1)
    opposing = ResolvePermanent("Grizzly Bears", owner: p2)
    opposing.add_counter(Magic::Counters::Plus1Plus1)
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    bears.add_counter(Magic::Counters::Minus1Minus1)
    game.settle!
    expect(counters).to eq(2)
  end
end
