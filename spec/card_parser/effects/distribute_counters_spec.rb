# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Distribute two +1/+1 counters among one or two target creatures." do
  include_context "two player game"

  let(:text) { "Parsed Distribute {W}{B}\nSorcery\nDistribute two +1/+1 counters among one or two target creatures.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedDistribute)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let(:card) { Card("Parsed Distribute", owner: p1) }
  let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:other) { ResolvePermanent("Grizzly Bears", owner: p2) }

  def cast(*targets)
    p1.hand.add(card)
    p1.add_mana(white: 1, black: 1)
    p1.cast(card:) do |action|
      action.targeting(*targets)
      action.pay_mana(white: 1, black: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "puts both counters on a single target" do
    cast(bears)

    expect(bears.power).to eq(4)
    expect(bears.toughness).to eq(4)
  end

  it "puts one counter on each of two targets" do
    cast(bears, other)

    expect(bears.power).to eq(3)
    expect(other.power).to eq(3)
  end

  context "three counters among up to three, then doubled (Biogenic Upgrade)" do
    let(:upgrade) do
      "Parsed Biogenic Upgrade {4}{G}{G}\nSorcery\n" \
        "Distribute three +1/+1 counters among one, two, or three target creatures, then double the number of " \
        "+1/+1 counters on each of those creatures.\n"
    end

    before do
      unless Magic::Cards.const_defined?(:ParsedBiogenicUpgrade)
        TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(upgrade)))
      end
    end

    let(:upgrade_card) { Card("Parsed Biogenic Upgrade", owner: p1) }
    let!(:third) { ResolvePermanent("Grizzly Bears", owner: p1) }

    def counters_on(creature) = creature.counters.of_type(Magic::Counters::Plus1Plus1).count

    def cast_upgrade(*targets, **distribution)
      p1.hand.add(upgrade_card)
      p1.add_mana(green: 6)
      p1.cast(card: upgrade_card) do |action|
        action.targeting(*targets, **distribution)
        action.pay_mana(generic: { green: 4 }, green: 2)
      end
      game.stack.resolve!
      game.settle!
    end

    it "is supported" do
      expect(Magic::CardParser::Coverage.check(upgrade)).to be_supported
    end

    it "puts all three on one target, then doubles to six" do
      cast_upgrade(bears)

      expect(counters_on(bears)).to eq(6)
      expect(bears.power).to eq(8)
    end

    it "divides as chosen between two targets, then doubles each" do
      cast_upgrade(bears, other, distribution: { bears => 2, other => 1 })

      expect(counters_on(bears)).to eq(4)
      expect(counters_on(other)).to eq(2)
    end

    it "puts one on each of three targets, doubling counters already there" do
      third.add_counter(Magic::Counters::Plus1Plus1)
      cast_upgrade(bears, other, third)

      expect(counters_on(bears)).to eq(2)
      expect(counters_on(other)).to eq(2)
      expect(counters_on(third)).to eq(4)
    end

    it "needs a distribution for two targets" do
      expect { cast_upgrade(bears, other) }.to raise_error(/must divide 3/)
    end

    it "rejects a distribution that doesn't add up to three" do
      expect { cast_upgrade(bears, other, distribution: { bears => 1, other => 1 }) }.to raise_error(/must divide 3/)
    end
  end
end
