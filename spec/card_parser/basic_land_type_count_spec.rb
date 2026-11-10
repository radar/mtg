# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'where X is the number of Swamps you control'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Drain {2}{B}\nSorcery\n~ deals X damage to target creature and you gain X life, where X is the number of Swamps you control.\n")
  end

  it "counts basic land types" do
    2.times { ResolvePermanent("Swamp") }
    ResolvePermanent("Island")
    bears = ResolvePermanent("Grizzly Bears")
    card = Card("Test Drain", owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 3)
    life = p1.life
    p1.cast(card:) { |a| a.pay_mana(generic: { black: 2 }, black: 1); a.targeting(bears) }
    game.stack.resolve!
    game.settle!
    expect(bears.damage).to eq(2)
    expect(p1.life).to eq(life + 2)
  end
end
