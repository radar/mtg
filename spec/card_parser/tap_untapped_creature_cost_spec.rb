# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "Parsed '{T}, Tap an untapped creature you control: Add one mana of any color.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) { "Parsed Drum {1}\nArtifact\n{T}, Tap an untapped creature you control: Add one mana of any color.\n" }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:drum) { ResolvePermanent("Parsed Drum", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }

  it "taps itself and an untapped creature for one mana of any color" do
    p1.activate_ability(ability: drum.activated_abilities.first) { |a| a.pay_multi_tap([bears]).choose(:red) }

    expect(p1.mana_pool[:red]).to eq(1)
    expect(drum).to be_tapped
    expect(bears).to be_tapped
  end

  it "can't be paid without an untapped creature" do
    bears.tap!

    expect(drum.activated_abilities.first.costs.last.can_pay?(p1)).to be(false)
  end

  it "can't tap an opponent's creature" do
    theirs = ResolvePermanent("Grizzly Bears", owner: p2)

    expect { p1.activate_ability(ability: drum.activated_abilities.first) { |a| a.pay_multi_tap([theirs]).choose(:red) } }
      .to raise_error(/Tap exactly 1/)
  end
end
