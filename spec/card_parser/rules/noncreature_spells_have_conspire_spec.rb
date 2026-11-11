# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Each noncreature spell you cast has conspire." do
  include_context "two player game"

  let(:text) { "Parsed Scheme Board {3}{R}{G}\nEnchantment\nEach noncreature spell you cast has conspire.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedSchemeBoard)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:board) { ResolvePermanent("Parsed Scheme Board", owner: p1) }

  def cast_bolt(&block)
    card = Card("Lightning Bolt", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 1)
    p1.cast(card:) do |action|
      block&.call(action)
      action.pay_mana(red: 1).targeting(p2)
    end
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "lets a noncreature spell conspire" do
    reds = [ResolvePermanent("Sizzling Changeling", owner: p1), ResolvePermanent("Sizzling Changeling", owner: p1)]
    cast_bolt { _1.conspire(*reds) }
    game.skip_choice!
    game.stack.resolve!

    expect(reds).to all(be_tapped)
    expect(p2.life).to eq(14)
  end

  it "doesn't grant conspire to creature spells" do
    reds = [ResolvePermanent("Sizzling Changeling", owner: p1), ResolvePermanent("Sizzling Changeling", owner: p1)]
    card = Card("Sizzling Changeling", owner: p1)
    p1.hand.add(card)
    p1.add_mana(red: 3)
    p1.cast(card:) do |action|
      action.auto_pay_mana
      expect { action.conspire(*reds) }.to raise_error(/does not have conspire/)
    end
  end
end
