# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Each opponent exiles cards from the top of their library until they have exiled cards with total mana value 5 or greater this way. Until end of turn, you may cast cards exiled this way without paying their mana costs." do
  include_context "two player game"

  let(:text) do
    "Parsed Harvest Dream {5}{U}\nSorcery\n" \
      "Each opponent exiles cards from the top of their library until they have exiled cards with total mana value 5 or greater this way. Until end of turn, you may cast cards exiled this way without paying their mana costs.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedHarvestDream)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  def stock_library(*names)
    p2.library.to_a.each { p2.library.remove(_1) }
    cards = names.map { Card(_1, owner: p2) }
    cards.reverse.each { p2.library.add(_1) }
    cards
  end

  def cast_harvest
    spell = Card("Parsed Harvest Dream", owner: p1)
    p1.hand.add(spell)
    p1.add_mana(blue: 6)
    p1.cast(card: spell) { _1.pay_mana(generic: { blue: 5 }, blue: 1) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles until the total mana value reaches 5" do
    cards = stock_library("Forest", "Courser Of Kruphix", "Courser Of Kruphix", "Mountain")
    cast_harvest

    expect(cards.map { _1.zone.exile? }).to eq([true, true, true, false]) # 0 + 3 + 3 = 6
  end

  it "lets you cast an exiled nonland card for free this turn" do
    exiled, = stock_library("Courser Of Kruphix", "Courser Of Kruphix")
    cast_harvest
    p1.cast(card: exiled)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Courser of Kruphix")
  end

  it "does not let the opponent cast them" do
    top, = stock_library("Courser Of Kruphix", "Courser Of Kruphix")
    cast_harvest

    expect(game.play_permissions.permits?(top, p2)).to be(false)
  end

  it "gives no permission to exiled lands" do
    land, = stock_library("Forest", "Courser Of Kruphix", "Courser Of Kruphix")
    cast_harvest

    expect(game.play_permissions.permits?(land, p1)).to be(false)
  end
end
