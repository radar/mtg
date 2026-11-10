# frozen_string_literal: true

require "spec_helper"

RSpec.describe "storm keyword" do
  include_context "two player game"

  let(:text) { "Parsed Storm Tonic {W}\nInstant\nStorm\nYou gain 1 life.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedStormTonic)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  def cast_tonic
    p1.add_mana(white: 1)
    p1.cast(card: Card("Parsed Storm Tonic", owner: p1)) { |a| a.pay_mana(white: 1) }
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "makes no copies when it is the first spell cast this turn" do
    cast_tonic

    expect(p1.life).to eq(21)
  end

  it "makes a copy for each spell cast before it this turn" do
    2.times { cast_tonic }
    life_before = p1.life
    cast_tonic

    expect(p1.life - life_before).to eq(3)
  end

  describe "as a triggered ability" do
    before do
      2.times { cast_tonic }
      p1.add_mana(white: 1)
      p1.cast(card: Card("Parsed Storm Tonic", owner: p1)) { |a| a.pay_mana(white: 1) }
    end

    def copies = game.stack.select { _1.is_a?(Magic::Stack::SpellCopy) }

    it "puts the storm trigger on the stack above the spell, with no copies yet" do
      expect(game.stack.count).to eq(2)
      expect(game.stack.first).to be_a(Magic::TriggeredAbility::Storm)
      expect(copies).to be_empty
    end

    it "puts the copies on the stack above the original when the trigger resolves" do
      game.stack.resolve_top!

      expect(game.stack.map(&:class)).to eq([Magic::Stack::SpellCopy, Magic::Stack::SpellCopy, Magic::Actions::Cast])
      expect(p1.life).to eq(23)
    end

    it "makes no copies when the trigger is countered" do
      game.stack.counter!(game.stack.first)
      game.stack.resolve!
      game.settle!

      expect(copies).to be_empty
      expect(p1.life).to eq(24)
    end
  end
end
