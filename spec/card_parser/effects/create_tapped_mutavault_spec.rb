# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'When ~ enters, create a tapped Mutavault token.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Explorer {2}{G}\nCreature — Shapeshifter\nWhen ~ enters, create a tapped Mutavault token.\n2/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "creates a tapped Mutavault" do
    ResolvePermanent("Parsed Explorer", owner: p1)
    game.settle!
    game.stack.resolve!
    game.settle!

    mutavault = p1.permanents.find { _1.name == "Mutavault" }
    expect(mutavault).not_to be_nil
    expect(mutavault).to be_tapped
  end
end
