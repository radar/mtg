# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'Exile N cards from your graveyard' cost" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  before do
    load_card("Test Frog {1}{U}\nCreature — Frog\nExile three cards from your graveyard: ~ gains flying until end of turn.\n1/1\n")
  end

  let!(:frog) { ResolvePermanent("Test Frog") }

  it "exiles three graveyard cards to gain flying" do
    cards = 3.times.map { Card("Test Frog", owner: p1).tap { p1.graveyard.add(_1) } }
    ability = frog.activated_abilities.first
    p1.activate_ability(ability:) { |a| a.pay_exile_from_graveyard(cards) }
    game.stack.resolve!
    game.settle!

    expect(frog.flying?).to eq(true)
    expect(p1.graveyard.cards).to be_empty
  end

  it "cannot be paid with too few cards" do
    cards = 2.times.map { Card("Test Frog", owner: p1).tap { p1.graveyard.add(_1) } }
    ability = frog.activated_abilities.first
    expect { p1.activate_ability(ability:) { |a| a.pay_exile_from_graveyard(cards) } }.to raise_error(StandardError)
  end
end

RSpec.describe "CardParser generated 'it gains' after counters are put on ~" do
  include CardParserHelpers
  include_context "two player game"

  it "parses the self-referencing pronoun" do
    text = "Test Vampire {1}{B}\nCreature — Vampire\nWhenever one or more +1/+1 counters are put on ~, it gains menace until end of turn.\n1/1\n"
    source = Magic::CardGenerator.generate(Magic::CardParser.parse(text))
    expect(source).to include('give_keyword')
  end
end
