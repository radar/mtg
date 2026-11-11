# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Reveal cards from the top of your library until you reveal X permanent cards, where X is the number of colors among permanents you control. Put any number of those permanent cards onto the battlefield, then put the rest of the revealed cards on the bottom of your library in a random order." do
  include_context "two player game"

  let(:text) do
    "Parsed Green Awakener {G}\nCreature — Druid\n" \
      "When ~ enters, reveal cards from the top of your library until you reveal X permanent cards, where X is the number of colors among permanents you control. " \
      "Put any number of those permanent cards onto the battlefield, then put the rest of the revealed cards on the bottom of your library in a random order.\n1/1\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedGreenAwakener)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  def library_top(*cards)
    p1.library.to_a.each { p1.library.remove(_1) }
    cards.reverse.each { p1.library.add(_1) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "reveals until one permanent card (one color among permanents) and offers it" do
    island = Card("Island", owner: p1)
    instant = Card("Lightning Bolt", owner: p1)
    bears = Card("Grizzly Bears", owner: p1)
    library_top(instant, bears, island)
    ResolvePermanent("Parsed Green Awakener", owner: p1)
    game.settle!

    choice = game.choices.first
    expect(choice.permanent_cards).to eq([bears])
    game.resolve_choice!(cards: [bears])

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end

  it "puts the unchosen revealed cards on the bottom of the library" do
    instant = Card("Lightning Bolt", owner: p1)
    bears = Card("Grizzly Bears", owner: p1)
    island = Card("Island", owner: p1)
    library_top(instant, bears, island)
    ResolvePermanent("Parsed Green Awakener", owner: p1)
    game.settle!
    game.resolve_choice!(cards: [])

    expect(p1.library.first).to eq(island)
    expect(p1.library.to_a.last(2)).to contain_exactly(instant, bears)
  end
end
