# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe Magic::CardParser::Rules::BlightCost do
  include CardParserHelpers
  include_context "two player game"

  it "parses an optional blight into the kicker plumbing" do
    rule = described_class.parse("As an additional cost to cast ~, you may blight 2.")

    expect(rule).to eq(described_class.new(amount: 2, mana: nil))
    expect(rule.body_source).to include("def kicker_cost")
    expect(rule.body_source).to include("Costs::BlightKicker.new(amount: 2)")
  end

  it "parses a required blight with a mana alternative" do
    rule = described_class.parse("As an additional cost to cast ~, blight 1 or pay {3}.")

    expect(rule).to eq(described_class.new(amount: 1, mana: { generic: 3 }))
    expect(rule.body_source).to include("def additional_costs")
    expect(rule.body_source).to match(/Costs::BlightOrMana\.new\(self, blight_amount: 1, mana_cost: \{(:generic=>|generic: )3\}\)/)
  end

  describe "\"blight 1 or pay {3}\" as an additional cost" do
    let(:text) do
      "Parsed Blight Pay {1}{B}\nInstant\nAs an additional cost to cast this spell, blight 1 or pay {3}.\nTarget creature gets -2/-2 until end of turn.\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    let(:spell) { Card("Parsed Blight Pay", owner: p1) }
    let!(:victim) { ResolvePermanent("Grizzly Bears", owner: p2) }

    it "is paid by blighting a creature" do
      own = ResolvePermanent("Serra Angel", owner: p1)
      p1.add_mana(black: 2)
      p1.cast(card: spell) { |a| a.pay_mana(generic: { black: 1 }, black: 1).pay_blight_or_mana(own).targeting(victim) }
      game.stack.resolve!
      game.tick!

      expect(own.counters.of_type(Magic::Counters::Minus1Minus1).count).to eq(1)
      expect(victim.toughness).to eq(0)
    end

    it "is paid with {3} instead" do
      p1.add_mana(black: 5)
      p1.cast(card: spell) { |a| a.pay_mana(generic: { black: 1 }, black: 1).pay_blight_or_mana(generic: { black: 3 }).targeting(victim) }

      expect(p1.mana_pool.values.sum).to eq(0)
    end

    it "can't be cast without paying it" do
      p1.add_mana(black: 2)
      expect { p1.cast(card: spell) { |a| a.pay_mana(generic: { black: 1 }, black: 1).targeting(victim) } }.to raise_error(/Additional costs have not been paid/)
    end
  end

  it "ignores other forms and other costs" do
    expect(described_class.parse("As an additional cost to cast ~, blight X.")).to be_nil
    expect(described_class.parse("As an additional cost to cast ~, you may behold a Dragon.")).to be_nil
  end

  describe "\"If this spell's additional cost was paid, ...\"" do
    let(:text) do
      "Parsed Blight Hex {B}\nInstant\nAs an additional cost to cast this spell, you may blight 1. (You may put a -1/-1 counter on a creature you control.)\n" \
        "Destroy target creature with mana value 2 or less. If this spell's additional cost was paid, you gain 2 life.\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    let(:spell) { Card("Parsed Blight Hex", owner: p1) }
    let!(:victim) { ResolvePermanent("Grizzly Bears", owner: p2) }

    it "does the base effect without blighting" do
      p1.add_mana(black: 1)
      p1.hand.add(spell)
      p1.cast(card: spell) { |a| a.pay_mana(black: 1).targeting(victim) }
      game.stack.resolve!

      expect(victim.card.zone).to be_graveyard
      expect(p1.life).to eq(20)
    end

    it "gains life and puts a -1/-1 counter on your creature when blighted" do
      own = ResolvePermanent("Grizzly Bears", owner: p1)
      p1.add_mana(black: 1)
      p1.hand.add(spell)
      p1.cast(card: spell) { |a| a.pay_mana(black: 1).pay_kicker(own).targeting(victim) }
      game.stack.resolve!

      expect(own.counters.of_type(Magic::Counters::Minus1Minus1).count).to eq(1)
      expect(victim.card.zone).to be_graveyard
      expect(p1.life).to eq(22)
    end
  end

  describe "\"If this spell's additional cost was paid, exile the top three cards instead\"" do
    let(:text) do
      "Parsed Blight Curiosity {2}{R}\nSorcery\nAs an additional cost to cast this spell, you may blight 1. (You may put a -1/-1 counter on a creature you control.)\n" \
        "Exile the top two cards of your library. If this spell's additional cost was paid, exile the top three cards instead. Until the end of your next turn, you may play those cards.\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    let(:spell) { Card("Parsed Blight Curiosity", owner: p1) }

    it "exiles two playable cards without blighting" do
      top = p1.library.first(3)
      p1.add_mana(red: 3)
      p1.hand.add(spell)
      p1.cast(card: spell) { |a| a.pay_mana(generic: { red: 2 }, red: 1) }
      game.stack.resolve!

      expect(top.first(2).map { |c| c.zone.exile? }).to all(be(true))
      expect(top.first(2).map { |c| game.play_permissions.permits?(c, p1) }).to all(be_truthy)
      expect(top.last.zone).not_to be_exile
    end

    it "exiles three playable cards when blighted" do
      top = p1.library.first(3)
      own = ResolvePermanent("Grizzly Bears", owner: p1)
      p1.add_mana(red: 3)
      p1.hand.add(spell)
      p1.cast(card: spell) { |a| a.pay_mana(generic: { red: 2 }, red: 1).pay_kicker(own) }
      game.stack.resolve!

      expect(top.map { |c| c.zone.exile? }).to all(be(true))
      expect(top.map { |c| game.play_permissions.permits?(c, p1) }).to all(be_truthy)
    end
  end

  describe "\"... instead if this spell's additional cost was paid\"" do
    let(:text) do
      "Parsed Blight Strike {R}\nSorcery\nAs an additional cost to cast this spell, you may blight 1. (You may put a -1/-1 counter on a creature you control.)\n" \
        "~ deals 2 damage to target creature. It deals 4 damage to that creature instead if this spell's additional cost was paid.\n"
    end

    before do
      expect(Magic::CardParser::Coverage.check(text)).to be_supported
      load_card(text)
      go_to_main_phase!
    end

    let(:spell) { Card("Parsed Blight Strike", owner: p1) }
    let!(:victim) { ResolvePermanent("Serra Angel", owner: p2) }

    it "deals 2 damage without blighting" do
      p1.add_mana(red: 1)
      p1.hand.add(spell)
      p1.cast(card: spell) { |a| a.pay_mana(red: 1).targeting(victim) }
      game.stack.resolve!

      expect(victim.damage).to eq(2)
    end

    it "deals 4 damage when blighted" do
      own = ResolvePermanent("Grizzly Bears", owner: p1)
      p1.add_mana(red: 1)
      p1.hand.add(spell)
      p1.cast(card: spell) { |a| a.pay_mana(red: 1).pay_kicker(own).targeting(victim) }
      game.stack.resolve!

      expect(own.counters.of_type(Magic::Counters::Minus1Minus1).count).to eq(1)
      expect(victim.damage).to eq(4)
    end
  end
end
