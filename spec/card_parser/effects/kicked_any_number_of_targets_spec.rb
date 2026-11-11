# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Effects::KickedAnyNumberOfTargets do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Divine Resilience {W}\nInstant\nKicker {2}{W}\n" \
      "Target creature you control gains indestructible until end of turn. If ~ was kicked, instead any number of " \
      "target creatures you control gain indestructible until end of turn.\n"
  end

  before do
    load_card(text) unless Magic::Cards.const_defined?(:ParsedDivineResilience)
  end

  let!(:bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other_bear) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:theirs) { ResolvePermanent("Grizzly Bears", owner: p2) }
  let(:card) { Card("Parsed Divine Resilience", owner: p1).tap { p1.hand.add(_1) } }

  def cast!(*targets, kicked: false)
    p1.add_mana(white: kicked ? 4 : 1)
    p1.cast(card:) do |action|
      action.pay_mana(white: 1)
      action.pay_kicker(generic: { white: 2 }, white: 1) if kicked
      action.targeting(*targets)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "only targets creatures you control" do
    expect(card.target_choices).to contain_exactly(bear, other_bear)
  end

  context "unkicked" do
    it "gives one target creature indestructible" do
      cast!(bear)

      expect(bear.indestructible?).to be(true)
      expect(other_bear.indestructible?).to be(false)
    end

    it "can't target two creatures" do
      expect { cast!(bear, other_bear) }.to raise_error(Magic::IllegalAction, /exactly one target/)
    end

    it "can't be cast with no target" do
      expect { cast! }.to raise_error(Magic::IllegalAction, /exactly one target/)
    end
  end

  context "kicked" do
    it "gives every chosen creature indestructible" do
      cast!(bear, other_bear, kicked: true)

      expect(bear.indestructible?).to be(true)
      expect(other_bear.indestructible?).to be(true)
      expect(theirs.indestructible?).to be(false)
    end

    it "may target just one" do
      cast!(other_bear, kicked: true)

      expect(other_bear.indestructible?).to be(true)
      expect(bear.indestructible?).to be(false)
    end

    it "may target none" do
      cast!(kicked: true)

      expect(bear.indestructible?).to be(false)
      expect(p1.graveyard.cards.map(&:name)).to include("Parsed Divine Resilience")
    end
  end

  it "wears off at end of turn" do
    cast!(bear, other_bear, kicked: true)
    current_turn.end!
    current_turn.cleanup!
    game.tick!

    expect(bear.indestructible?).to be(false)
  end
end
