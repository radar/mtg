# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'enters with X +1/+1 counters'" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  it "puts X counters on the creature as it enters" do
    card_class = load_card(<<~TEXT)
      Test Hydra {X}{G}
      Creature — Hydra
      ~ enters with X +1/+1 counters on it.
      0/0
    TEXT
    card = card_class.new(game: game, owner: p1)
    p1.hand.add(card)
    p1.add_mana(green: 4)
    p1.cast(card:, value_for_x: 3) { |a| a.pay_mana(x: { green: 3 }, green: 1) }
    game.stack.resolve!
    game.settle!

    creature = p1.creatures.first
    expect([creature.power, creature.toughness]).to eq([3, 3])
  end
end
