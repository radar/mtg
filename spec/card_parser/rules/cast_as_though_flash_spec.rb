# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::CastAsThoughFlash do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Fae Trickster {3}{U}\nCreature — Faerie Wizard\nFlash\nFlying\nYou may cast spells as though they had flash.\n4/2\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
  end

  def cast_bears(player)
    card = Card("Grizzly Bears", owner: player).tap { player.hand.add(_1) }
    player.add_mana(green: 2)
    player.cast(card:) { _1.pay_mana(generic: { green: 1 }, green: 1) }
  end

  # Turn 1 is still in its beginning step, so a creature spell needs flash.
  it "lets its controller cast a creature outside a main phase" do
    ResolvePermanent("Parsed Fae Trickster", owner: p1)
    cast_bears(p1)
    game.stack.resolve!

    expect(p1.creatures.map(&:name)).to include("Grizzly Bears")
  end

  it "doesn't help the opponent" do
    ResolvePermanent("Parsed Fae Trickster", owner: p1)

    expect { cast_bears(p2) }.to raise_error(Magic::IllegalAction)
  end

  it "stops once it leaves the battlefield" do
    trickster = ResolvePermanent("Parsed Fae Trickster", owner: p1)
    trickster.destroy!
    game.settle!

    expect { cast_bears(p1) }.to raise_error(Magic::IllegalAction)
  end

  it "takes a type filter" do
    rule = described_class.parse("You may cast creature spells as though they had flash.")
    expect(rule.class_source("Flash")).to include('player == controller && card.type?("Creature")')
  end
end
