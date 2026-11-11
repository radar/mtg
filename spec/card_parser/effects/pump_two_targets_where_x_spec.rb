# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"When ~ enters, target creature you control gets +X/+0 ... and up to one target creature an opponent controls gets -0/-X ...\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Elf Ripper {3}{B}{B}\nCreature — Elf Assassin\n" \
      "When ~ enters, target creature you control gets +X/+0 until end of turn and up to one target creature an opponent controls gets -0/-X until end of turn, where X is the number of Elves you control plus the number of Elf cards in your graveyard.\n4/4\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedElfRipper)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:enemy) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let!(:elf_in_graveyard) { Card("Llanowar Elves", owner: p1).tap { p1.graveyard.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "when it enters" do
    before do
      ResolvePermanent("Parsed Elf Ripper", owner: p1)
      game.resolve_choice!(target: bears)
      game.tick!
    end

    # The Ripper (an Elf) plus one Elf card in the graveyard.
    it "pumps the chosen creature by the number of Elves" do
      expect(bears.power).to eq(4)
      expect(bears.toughness).to eq(2)
    end

    it "shrinks the opponent's chosen creature" do
      game.resolve_choice!(target: enemy)

      expect(enemy.power).to eq(2)
      expect(enemy.toughness).to eq(0)
    end

    it "lets the second target go unchosen" do
      game.skip_choice!

      expect(enemy.toughness).to eq(2)
    end
  end
end
