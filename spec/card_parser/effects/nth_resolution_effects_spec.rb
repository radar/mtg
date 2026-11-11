# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "If this is the second time this ability has resolved this turn, all creatures you control gain deathtouch until end of turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Venom Connoisseur {1}{G}\nCreature — Human Druid\n" \
      "Alliance — Whenever another creature you control enters, this creature gains deathtouch until end of turn. " \
      "If this is the second time this ability has resolved this turn, all creatures you control gain deathtouch until end of turn.\n2/2\n"
  end

  before { load_card(text) }

  let!(:connoisseur) { ResolvePermanent("Parsed Venom Connoisseur", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives only itself deathtouch the first time" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    expect(connoisseur).to be_deathtouch
    expect(bears).not_to be_deathtouch
  end

  it "gives all your creatures deathtouch the second time" do
    bears = ResolvePermanent("Grizzly Bears", owner: p1)
    lions = ResolvePermanent("Savannah Lions", owner: p1)
    opposing = ResolvePermanent("Grizzly Bears", owner: p2)
    expect(bears).to be_deathtouch
    expect(lions).to be_deathtouch
    expect(opposing).not_to be_deathtouch
  end
end
