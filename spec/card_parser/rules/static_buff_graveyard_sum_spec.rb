# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"~ gets +1/+1 for each creature you control and each creature card in your graveyard.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Adherents {1}{G}\nCreature — Elf\n~ gets +1/+1 for each creature you control and each creature card in your graveyard.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedAdherents)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:adherents) { ResolvePermanent("Parsed Adherents", owner: p1) }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "counts itself among the creatures you control" do
    expect(adherents.power).to eq(2)
    expect(adherents.toughness).to eq(2)
  end

  it "counts other creatures you control" do
    ResolvePermanent("Grizzly Bears", owner: p1)

    expect(adherents.power).to eq(3)
  end

  it "counts creature cards in your graveyard" do
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    p1.graveyard.add(Card("Grizzly Bears", owner: p1))
    game.tick!

    expect(adherents.power).to eq(4)
    expect(adherents.toughness).to eq(4)
  end

  it "ignores creatures an opponent controls" do
    ResolvePermanent("Grizzly Bears", owner: p2)

    expect(adherents.power).to eq(2)
  end
end
