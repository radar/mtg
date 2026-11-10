# frozen_string_literal: true

require "spec_helper"

RSpec.describe "When ~ enters, you may sacrifice another creature. If you do, you gain X life and draw X cards, where X is that creature's power." do
  include_context "two player game"

  let(:text) do
    "Parsed Power Harvester {2}{G}\nCreature — Elf Druid\nWhen ~ enters, you may sacrifice another creature. If you do, you gain X life and draw X cards, where X is that creature's power.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPowerHarvester)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  def enter_harvester
    ResolvePermanent("Parsed Power Harvester", owner: p1)
    game.settle!
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "gains life and draws cards equal to the sacrificed creature's power" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    life = p1.life
    hand = p1.hand.cards.size
    enter_harvester
    game.resolve_choice!

    expect(p1.life).to eq(life + 2)
    expect(p1.hand.cards.size).to eq(hand + 2)
    expect(p1.graveyard.cards.map(&:name)).to eq(["Grizzly Bears"])
  end

  it "does nothing when declined" do
    ResolvePermanent("Grizzly Bears", owner: p1)
    life = p1.life
    enter_harvester
    game.skip_choice!

    expect(p1.life).to eq(life)
    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end
end
