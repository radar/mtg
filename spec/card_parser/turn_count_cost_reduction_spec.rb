# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'costs {1} less to cast for each ... this turn'" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  it "reduces by the cards you've drawn this turn" do
    load_card("Test Inferior {3}{U}\nSorcery\n~ costs {1} less to cast for each card you've drawn this turn.\nDraw a card.\n")
    card = Card("Test Inferior", owner: p1)
    p1.hand.add(card)
    before_draw = card.self_mana_cost_adjustment[:generic].call
    p1.draw!
    game.settle!

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(before_draw - 1)
  end

  it "reduces by life your opponents have lost this turn" do
    load_card("Test Insight {4}{B}\nSorcery\n~ costs {1} less to cast for each 1 life your opponents have lost this turn.\nDraw a card.\n")
    card = Card("Test Insight", owner: p1)
    p1.hand.add(card)
    expect(card.self_mana_cost_adjustment[:generic].call).to eq(0)
    p2.lose_life(3)
    game.settle!

    expect(card.self_mana_cost_adjustment[:generic].call).to eq(-3)
  end
end
