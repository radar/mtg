# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "target creature gets -1/-1 until end of turn. If a creature died this turn, that creature gets -13/-13 until end of turn instead." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Tragic Banshee {4}{B}\nCreature — Spirit\n" \
      "Morbid — When this creature enters, target creature an opponent controls gets -1/-1 until end of turn. " \
      "If a creature died this turn, that creature gets -13/-13 until end of turn instead.\n5/3\n"
  end

  before { load_card(text) }

  let!(:dreadmaw) { ResolvePermanent("Colossal Dreadmaw", owner: p2) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives -1/-1 when no creature died this turn" do
    ResolvePermanent("Parsed Tragic Banshee", owner: p1)
    expect(dreadmaw.power).to eq(5)
    expect(dreadmaw.toughness).to eq(5)
  end

  it "gives -13/-13 instead when a creature died this turn" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    bears.destroy!
    game.settle!
    ResolvePermanent("Parsed Tragic Banshee", owner: p1)
    expect(dreadmaw.card.zone).to be_graveyard
  end
end
