# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser generated 'deals damage equal to twice the number of creatures you control'" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  it "deals twice the creature count to the target" do
    load_card("Test Blast {W}\nInstant\n~ deals damage equal to twice the number of creatures you control to target creature.\n")
    2.times { ResolvePermanent("Grizzly Bears") }
    load_card("Test Giant {4}{G}\nCreature — Giant\n5/5\n")
    giant = ResolvePermanent("Test Giant", owner: p2)

    card = Card("Test Blast", owner: p1)
    p1.hand.add(card)
    p1.add_mana(white: 1)
    p1.cast(card:) do |action|
      action.pay_mana(white: 1)
      action.targeting(giant)
    end
    game.stack.resolve!
    game.settle!

    expect(giant.damage).to eq(4)
  end
end
