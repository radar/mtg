# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Whenever you cast an instant or sorcery spell, copy it for each other instant and sorcery spell you've cast before it this turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Thousand-Year Storm {4}{U}{R}\nEnchantment\n" \
      "Whenever you cast an instant or sorcery spell, copy it for each other instant and sorcery spell you've cast before it this turn. " \
      "You may choose new targets for the copies.\n"
  end

  before do
    load_card(text)
    go_to_main_phase!
    ResolvePermanent("Parsed Thousand-Year Storm", owner: p1)
  end

  def bolt!
    p1.add_mana(red: 1)
    p1.cast(card: Card("Lightning Bolt", owner: p1)) { _1.pay_mana(red: 1); _1.targeting(p2) }
    game.settle!
    game.skip_choice! while game.choices.any?
    game.stack.resolve! until game.stack.empty?
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "copies nothing for the first spell, once for the second and twice for the third" do
    bolt!
    expect(p2.life).to eq(17)
    bolt!
    expect(p2.life).to eq(11)
    bolt!
    expect(p2.life).to eq(2)
  end

  it "doesn't copy an opponent's spells" do
    p2.add_mana(red: 2)
    2.times do
      p2.cast(card: Card("Lightning Bolt", owner: p2)) { _1.pay_mana(red: 1); _1.targeting(p1) }
      game.settle!
      game.stack.resolve! until game.stack.empty?
    end
    expect(p1.life).to eq(14)
  end
end
