# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Search your library for a basic land card, put it onto the battlefield tapped, then shuffle. Then if you control seven or more lands and/or Treefolk, create a 3/4 green Treefolk creature token with reach." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Sprigs {3}{G}
      Sorcery
      Search your library for a basic land card, put it onto the battlefield tapped, then shuffle. Then if you control seven or more lands and/or Treefolk, create a 3/4 green Treefolk creature token with reach.
    TEXT
  end
  let(:card) { Card("Parsed Sprigs", owner: p1) }

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    p1.hand.add(card)
    go_to_main_phase!
    p1.library.add(Card("Forest", owner: p1))
    p1.add_mana(green: 4)
  end

  def cast_it
    p1.cast(card:) { |a| a.pay_mana(green: 1, generic: { green: 3 }) }
    game.stack.resolve!
    game.resolve_choice!(targets: [game.choices.last.choices.first])
    game.settle!
  end

  def treefolk = p1.creatures.select { _1.type?("Treefolk") }

  it "makes no Treefolk below seven lands and Treefolk" do
    5.times { ResolvePermanent("Forest", owner: p1) }
    cast_it

    expect(p1.lands.count).to eq(6)
    expect(treefolk).to be_empty
  end

  it "counts the land fetched by the search" do
    6.times { ResolvePermanent("Forest", owner: p1) }
    cast_it

    expect(p1.lands.count).to eq(7)
    expect(treefolk.size).to eq(1)
  end
end
