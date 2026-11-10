# frozen_string_literal: true

require "spec_helper"

RSpec.describe "partner keywords" do
  include_context "two player game"

  it "parses Partner as a marker keyword" do
    expect(Magic::CardParser::Rules::Keywords.parse("Partner").keywords).to eq([:partner])
  end

  it "parses Partner with a name" do
    rule = Magic::CardParser::Rules::Keywords.parse("Partner with Proud Mentor")
    expect(rule.keywords).to eq(['Keywords::PartnerWith.new("Proud Mentor")'])
  end

  it "builds a card with Partner" do
    text = "Parsed Partner Pal {1}{G}\nCreature — Elf\nPartner\n2/2\n"
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text))) unless Magic::Cards.const_defined?(:ParsedPartnerPal)
    card = Card("Parsed Partner Pal", owner: p1)
    expect(card.has_keyword?(:partner)).to be(true)
  end
end
