# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "Blasphemous Edict: a conditional alternative mana cost, and sacrificing thirteen creatures" do
  include_context "two player game"
  include CardParserHelpers

  let(:text) do
    "Parsed Edict {3}{B}{B}\nSorcery\n" \
      "You may pay {B} rather than pay this spell's mana cost if there are thirteen or more creatures on the battlefield.\n" \
      "Each player sacrifices thirteen creatures of their choice.\n"
  end
  let!(:card_class) { load_card(text) }
  let(:card) { Card("Parsed Edict", owner: p1) }

  before { go_to_main_phase! }

  def creatures_for(player, count)
    Array.new(count) { ResolvePermanent("Grizzly Bears", owner: player) }
  end

  def cast_for_b
    p1.hand.add(card)
    p1.add_mana(black: 1)
    p1.cast_as(:alternative, card:) { _1.pay_mana(black: 1) }
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "with thirteen or more creatures on the battlefield" do
    let!(:mine) { creatures_for(p1, 2) }
    let!(:theirs) { creatures_for(p2, 14) }

    it "can be cast for {B}; a player with thirteen or fewer creatures sacrifices them all, one with more picks thirteen" do
      cast_for_b
      game.stack.resolve!

      expect(p1.creatures).not_to be_empty
      choice = game.choices.last
      expect(choice.chooser).to eq(p2)
      expect { game.resolve_choice!(targets: theirs.first(12)) }.to raise_error(ArgumentError)

      game.resolve_choice!(targets: theirs.first(13))
      game.settle!

      expect(p1.creatures).to be_empty
      expect(p2.creatures).to eq([theirs.last])
    end
  end

  context "with fewer than thirteen creatures on the battlefield" do
    let!(:mine) { creatures_for(p1, 2) }

    it "can't be cast for {B}" do
      expect { cast_for_b }.to raise_error(Magic::IllegalAction, /alternative cost/)
    end

    it "can still be cast for its mana cost" do
      p1.hand.add(card)
      p1.add_mana(black: 5)
      p1.cast(card:) { _1.pay_mana(black: 2, generic: { black: 3 }) }
      game.stack.resolve!
      game.settle!

      expect(p1.creatures).to be_empty
    end
  end
end
