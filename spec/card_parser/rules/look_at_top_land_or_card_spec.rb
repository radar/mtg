# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Look at the top four cards of your library. You may put a land card from among them onto the battlefield tapped. If you don't, put a card from among them into your hand. ..." do
  include_context "two player game"

  let(:text) do
    "Parsed Planar Digger {4}{G}\nSorcery\nLook at the top four cards of your library. You may put a land card from among them onto the battlefield tapped. If you don't, put a card from among them into your hand. Put the rest on the bottom of your library in a random order.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedPlanarDigger)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    @bears = Array.new(3) { Card("Grizzly Bears", owner: p1) }
    @forest = Card("Forest", owner: p1)
    @bears.each { p1.library.add(_1) }
    p1.library.add(@forest)
  end

  def cast!
    cast_and_resolve(card: Card("Parsed Planar Digger", owner: p1), player: p1)
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts a chosen land onto the battlefield tapped" do
    cast!
    game.resolve_choice!(target: @forest)
    land = p1.lands.find { _1.name == "Forest" }
    expect(land).to be_tapped
    expect(p1.hand.cards).not_to include(@forest)
  end

  it "puts a card into hand when the land is declined" do
    cast!
    game.resolve_choice!(target: @forest, to_hand: true)
    expect(p1.hand.cards).to include(@forest)
    expect(p1.lands).to be_empty
  end

  it "puts a non-land card into hand" do
    cast!
    game.resolve_choice!(target: @bears.last)
    expect(p1.hand.cards).to include(@bears.last)
  end

  it "puts the rest on the bottom of the library" do
    cast!
    game.resolve_choice!(target: @forest)
    expect(p1.library.cards.last(3)).to match_array(@bears)
  end
end
