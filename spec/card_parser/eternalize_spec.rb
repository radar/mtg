# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated Eternalize" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  let!(:card_class) do
    load_card(<<~TEXT)
      Test Eternal {1}{G}
      Creature — Snake Druid
      Eternalize {2}{G}{G}
      1/4
    TEXT
  end
  let(:card) { card_class.new(game: game, owner: p1).tap { |c| p1.graveyard.add(c) } }

  it "makes a 4/4 black Zombie token copy and exiles the card" do
    p1.add_mana(green: 4)
    p1.activate_ability(ability: card.graveyard_abilities.first) { _1.pay_mana(generic: { green: 2 }, green: 2) }
    game.stack.resolve!
    game.settle!

    token = p1.creatures.first
    expect(token).to be_token
    expect([token.power, token.toughness]).to eq([4, 4])
    expect(token.colors).to eq([:black])
    expect(token.type?("Zombie")).to eq(true)
    expect(p1.graveyard.cards).not_to include(card)
  end
end
