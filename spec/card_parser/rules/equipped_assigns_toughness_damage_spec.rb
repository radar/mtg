# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "As long as equipped creature's toughness is greater than its power, it assigns combat damage equal to its toughness rather than its power." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Bark {1}{W}
      Artifact — Equipment
      As long as equipped creature's toughness is greater than its power, it assigns combat damage equal to its toughness rather than its power.
      Equip {1}
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:bark) { ResolvePermanent("Parsed Bark", owner: p1) }
  let!(:courser) { ResolvePermanent("Courser Of Kruphix", owner: p1) } # 2/4

  it "uses toughness while toughness is greater than power" do
    bark.attach_to!(courser)
    game.tick!

    expect(courser.assigns_toughness_damage?).to be(true)
    expect(courser.combat_damage_amount).to eq(4)
  end

  it "uses power when toughness isn't greater" do
    bark.attach_to!(courser)
    courser.modify_power(4)
    game.tick!

    expect(courser.assigns_toughness_damage?).to be(false)
  end

  it "uses power when unequipped" do
    expect(courser.assigns_toughness_damage?).to be(false)
  end
end
