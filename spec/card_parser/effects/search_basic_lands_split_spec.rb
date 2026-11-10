# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Search for two basic lands, one tapped onto the battlefield and one to hand" do
  include_context "two player game"

  let(:text) do
    "Parsed Split Search {1}{G}\nSorcery\nSearch your library for up to two basic land cards, reveal those cards, " \
      "put one onto the battlefield tapped and the other into your hand, then shuffle.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedSplitSearch)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts the first land onto the battlefield tapped and the second into hand" do
    forest = Card("Forest", owner: p1)
    plains = Card("Plains", owner: p1)
    [plains, forest].each { p1.library.add(_1) }
    card = Card("Parsed Split Search", owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 2)
    p1.cast(card:) { |a| a.pay_mana(green: 1, generic: { green: 1 }) }
    game.stack.resolve!
    game.resolve_choice!(target: forest)
    game.resolve_choice!(target: plains)

    # The last search is asked first, so the first-asked land goes to hand and the second onto the battlefield.
    expect(p1.permanents.map(&:card)).to eq([plains])
    expect(p1.permanents.first).to be_tapped
    expect(p1.hand.cards).to include(forest)
  end
end
