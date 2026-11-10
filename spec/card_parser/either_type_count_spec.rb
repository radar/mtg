# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "CardParser 'for each creature and/or enchantment you control'" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Test Growth {1}{G}\nEnchantment — Aura\nEnchant creature\nEnchanted creature gets +1/+1 for each creature and/or enchantment you control.\n")
  end

  it "counts creatures and enchantments you control" do
    bears = ResolvePermanent("Grizzly Bears")
    aura = Card("Test Growth", owner: p1)
    p1.hand.add(aura)
    p1.add_mana(green: 2)
    p1.cast(card: aura) { |a| a.pay_mana(generic: { green: 1 }, green: 1); a.targeting(bears) }
    game.stack.resolve!
    game.settle!
    # Bears + the Aura = 2
    expect(bears.power).to eq(4)
  end
end
