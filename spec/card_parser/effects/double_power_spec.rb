# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"Until end of turn, double target creature's power and it gains first strike\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Doubler {1}{R}\nInstant\nUntil end of turn, double target creature's power and it gains first strike.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedDoubler)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "doubles power and grants first strike" do
    angel = ResolvePermanent("Serra Angel", owner: p1)
    card = Card("Parsed Doubler", owner: p1).tap { p1.hand.add(_1) }

    p1.add_mana(red: 2)
    p1.cast(card:) { _1.pay_mana(generic: { red: 1 }, red: 1).targeting(angel) }
    game.stack.resolve!
    game.settle!

    expect(angel.power).to eq(8)
    expect(angel.toughness).to eq(4)
    expect(angel.first_strike?).to be(true)
  end

  context "with the duration last (Bulk Up)" do
    let(:bulk_up) do
      "Parsed Bulk Up {1}{R}\nInstant\nDouble target creature's power until end of turn.\nFlashback {4}{R}{R}\n"
    end

    before do
      unless Magic::Cards.const_defined?(:ParsedBulkUp)
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(bulk_up)))
      end
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(bulk_up)).to be_supported
    end

    it "doubles power until end of turn only" do
      angel = ResolvePermanent("Serra Angel", owner: p1)
      card = Card("Parsed Bulk Up", owner: p1).tap { p1.hand.add(_1) }

      p1.add_mana(red: 2)
      p1.cast(card:) { _1.pay_mana(generic: { red: 1 }, red: 1).targeting(angel) }
      game.stack.resolve!
      game.settle!

      expect(angel.power).to eq(8)
      expect(angel.toughness).to eq(4)
      expect(angel.first_strike?).to be(false)

      current_turn.end!
      current_turn.cleanup!
      game.tick!

      expect(angel.power).to eq(4)
    end
  end
end
