# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Create a 0/1 green Plant creature token. If you control seven or more lands with different names, create a 2/2 black Zombie creature token instead." do
  include_context "two player game"

  let(:text) do
    "Parsed Landfall Gardener {2}{G}\nCreature — Elf Druid\nWhenever a land you control enters, create a 0/1 green Plant creature token. If you control seven or more lands with different names, create a 2/2 black Zombie creature token instead.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLandfallGardener)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Landfall Gardener", owner: p1)
  end

  def tokens(name) = p1.creatures.select { _1.token? && _1.name == name }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes a Plant with fewer than seven differently named lands" do
    ResolvePermanent("Forest", owner: p1)
    game.settle!
    game.stack.resolve!
    expect(tokens("Plant")).not_to be_empty
    expect(tokens("Zombie")).to be_empty
  end

  it "makes a Zombie instead with seven differently named lands" do
    %w[Island Swamp Mountain Plains Evolving\ Wilds Command\ Tower].each { ResolvePermanent(_1, owner: p1) }
    game.settle!
    game.stack.resolve!
    ResolvePermanent("Forest", owner: p1)
    game.settle!
    game.stack.resolve!
    expect(tokens("Zombie").size).to eq(1)
    expect(tokens("Plant").size).to eq(6)
  end
end
