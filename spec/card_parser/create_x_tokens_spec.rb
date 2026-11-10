# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'Create X ... tokens'" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  it "creates as many tokens as the spell's X" do
    load_card("Test Decree {X}{W}\nSorcery\nCreate X 4/4 white Angel creature tokens with flying.\n")
    card = Card("Test Decree", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 3)
    p1.cast(card:, value_for_x: 2) { |a| a.pay_mana(x: { white: 2 }, white: 1) }
    game.stack.resolve!
    game.settle!

    angels = p1.creatures.select { _1.type?("Angel") }
    expect(angels.size).to eq(2)
    expect([angels.first.power, angels.first.toughness]).to eq([4, 4])
  end
end
