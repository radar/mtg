# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Exile the top half of a library, rounded up" do
  include_context "two player game"

  let(:text) do
    "Parsed Library Halver {2}{C}\nSorcery\nTarget opponent exiles the top half of their library, rounded up.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedLibraryHalver)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:spell) { Card("Parsed Library Halver", owner: p1).tap { p1.hand.add(_1) } }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles half of an odd-sized library, rounded up" do
    size = p2.library.count
    size += 1 if size.even? && p2.library.add(Card("Grizzly Bears", owner: p2))
    top = p2.library.first((size + 1) / 2)
    cast_and_resolve(card: spell, player: p1, targeting: p2)

    expect(p2.library.count).to eq(size - (size + 1) / 2)
    expect(game.exile.cards).to include(*top)
  end

  it "exiles half of an even-sized library" do
    p2.library.add(Card("Grizzly Bears", owner: p2)) if p2.library.count.odd?
    size = p2.library.count
    cast_and_resolve(card: spell, player: p1, targeting: p2)

    expect(p2.library.count).to eq(size / 2)
  end
end
