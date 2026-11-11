# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"If a spell or ability an opponent controls causes you to discard ~, put it onto the battlefield instead ...\" (Wilt-Leaf Liege)" do
  include CardParserHelpers
  include_context "two player game"

  before do
    [
      "Parsed Discard Liege {1}{G}{W}\nCreature — Elf Knight\nIf a spell or ability an opponent controls causes you to discard ~, " \
      "put it onto the battlefield instead of putting it into your graveyard.\n4/4\n",
      "Parsed Pilfering {1}{B}\nSorcery\nTarget opponent reveals their hand. You choose a nonland card from it. That player discards that card.\n",
      "Parsed Brain Rot {2}{B}\nSorcery\nTarget player discards a card.\n"
    ].each do |text|
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
    end
    go_to_main_phase!
  end

  def liege_in_hand(player)
    Card("Parsed Discard Liege", owner: player).tap { player.hand.add(_1) }
  end

  def cast_sorcery(name, target)
    card = Card(name, owner: p1)
    p1.hand.add(card)
    p1.add_mana(black: 3)
    p1.cast(card:) { |a| a.pay_mana(generic: { black: card.mana_value - 1 }, black: 1).targeting(target) }
    game.stack.resolve!
  end

  it "enters the battlefield when an opponent's spell makes you discard it (you choose)" do
    liege = liege_in_hand(p2)
    cast_sorcery("Parsed Brain Rot", p2)
    game.resolve_choice!(card: liege)
    game.settle!

    expect(p2.creatures.map(&:card)).to include(liege)
    expect(p2.graveyard.cards).not_to include(liege)
  end

  it "enters the battlefield when an opponent picks it from your revealed hand" do
    liege = liege_in_hand(p2)
    cast_sorcery("Parsed Pilfering", p2)
    game.resolve_choice!(card: liege)
    game.settle!

    expect(p2.creatures.map(&:card)).to include(liege)
  end

  it "goes to the graveyard when your own spell makes you discard it" do
    liege = liege_in_hand(p1)
    cast_sorcery("Parsed Brain Rot", p1)
    game.resolve_choice!(card: liege)
    game.settle!

    expect(p1.graveyard.cards).to include(liege)
    expect(p1.creatures.map(&:card)).not_to include(liege)
  end
end
