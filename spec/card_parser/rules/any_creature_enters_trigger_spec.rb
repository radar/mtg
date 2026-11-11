# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever a creature you control enters, ~ deals 1 damage to each opponent." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Impact Tremors {1}{R}\nEnchantment\n" \
      "Whenever a creature you control enters, this enchantment deals 1 damage to each opponent.\n"
  end

  before { load_card(text) }

  let!(:tremors) { ResolvePermanent("Parsed Impact Tremors", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "deals 1 damage to each opponent when a creature you control enters" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    expect(p2.life).to eq(19)
    expect(p1.life).to eq(20)
  end

  it "ignores an opponent's creature and noncreature permanents" do
    ResolvePermanent("Grizzly Bears", owner: p2)
    ResolvePermanent("Short Sword", owner: p1)
    expect(p2.life).to eq(20)
    expect(p1.life).to eq(20)
  end
end
