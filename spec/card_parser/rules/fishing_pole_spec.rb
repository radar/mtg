# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Equipped creature has \"{1}, {T}, Tap ~: Put a bait counter on ~.\" and the untap trigger" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Fishing Pole {1}\nArtifact — Equipment\n" \
      "Equipped creature has \"{1}, {T}, Tap Parsed Fishing Pole: Put a bait counter on Parsed Fishing Pole.\"\n" \
      "Whenever equipped creature becomes untapped, remove a bait counter from this Equipment. If you do, create a 1/1 blue Fish creature token.\n" \
      "Equip {2}\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:pole) { ResolvePermanent("Parsed Fishing Pole", owner: p1).tap { _1.attach_to!(bears); game.settle! } }

  def bait = pole.counters.of_type(Magic::Counters::Bait).count
  def fish = p1.creatures.select { _1.name == "Fish" }
  def granted = bears.activated_abilities.find { _1.is_a?(Magic::Cards::ParsedFishingPole::GrantedAbility) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gives only the equipped creature the ability" do
    expect(granted).not_to be_nil
    other = ResolvePermanent("Savannah Lions", owner: p1)
    expect(other.activated_abilities.grep(Magic::Cards::ParsedFishingPole::GrantedAbility)).to be_empty
  end

  it "taps the creature and the Pole to put a bait counter on the Pole, then makes a Fish when the creature untaps" do
    p1.add_mana(green: 1)
    p1.activate_ability(ability: granted) { _1.pay_mana(generic: { green: 1 }) }
    game.stack.resolve!
    expect(bait).to eq(1)
    expect(bears).to be_tapped
    expect(pole).to be_tapped

    bears.untap!
    game.settle!
    expect(bait).to eq(0)
    expect(fish.size).to eq(1)

    bears.tap!
    bears.untap!
    game.settle!
    expect(fish.size).to eq(1)
  end

  it "can't be activated while the Pole is tapped" do
    pole.tap!
    expect(granted.requirements_met?).to be(false)
  end
end
