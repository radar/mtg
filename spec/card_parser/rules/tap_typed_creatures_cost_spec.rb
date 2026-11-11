# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Parsed 'Tap three untapped Elves you control: Proliferate. Activate only as a sorcery.'" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Morcant {1}\nCreature — Elf\nTap three untapped Elves you control: Proliferate. Activate only as a sorcery.\n1/1\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "can't be paid without three untapped Elves" do
    morcant = ResolvePermanent("Parsed Morcant", owner: p1)
    cost = morcant.activated_abilities.first.costs.find { _1.is_a?(Magic::Costs::MultiTap) }

    expect(cost.count).to eq(3)
    expect(cost.can_pay?).to be(false)
  end

  it "can be paid with three untapped Elves, ignoring other creatures" do
    morcant = ResolvePermanent("Parsed Morcant", owner: p1)
    ResolvePermanent("Parsed Morcant", owner: p1)
    ResolvePermanent("Courser Of Kruphix", owner: p1)
    cost = morcant.activated_abilities.first.costs.find { _1.is_a?(Magic::Costs::MultiTap) }
    expect(cost.can_pay?).to be(false)

    ResolvePermanent("Parsed Morcant", owner: p1)
    expect(cost.can_pay?).to be(true)
    expect(cost.candidates.map(&:name).uniq).to eq(["Parsed Morcant"])
  end
end
