# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Whenever ~ enters or becomes tapped, tap up to one target creature and put a stun counter on it.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Shoal {2}{U}\nCreature — Merfolk\nWhenever ~ enters or becomes tapped, tap up to one target creature and put a stun counter on it.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:elves) { ResolvePermanent("Wood Elves", owner: p2) }

  def stuns(permanent) = permanent.counters.of_type(Magic::Counters::Stun).count

  it "taps and stuns a creature when it enters" do
    ResolvePermanent("Parsed Shoal", owner: p1)
    game.resolve_choice!(target: bears)
    game.settle!

    expect(bears).to be_tapped
    expect(stuns(bears)).to eq(1)
  end

  it "taps and stuns a creature when it becomes tapped" do
    shoal = ResolvePermanent("Parsed Shoal", owner: p1)
    game.skip_choice!
    game.settle!

    shoal.tap!
    game.settle!
    game.resolve_choice!(target: elves)
    game.settle!

    expect(elves).to be_tapped
    expect(stuns(elves)).to eq(1)
  end
end
