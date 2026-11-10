# frozen_string_literal: true

require "spec_helper"

RSpec.describe %(As ~ enters, it becomes your choice of a 3/3 creature with flying, a 2/5 creature with vigilance, or a 0/12 creature with defender.) do
  include_context "two player game"

  let(:text) do
    "Parsed Form Taker {3}{U}\nCreature — Shapeshifter\n" \
      "As ~ enters, it becomes your choice of a 3/3 creature with flying, a 2/5 creature with vigilance, or a 0/12 creature with defender.\n" \
      "*/*\n"
  end
  let(:keywords) { Magic::Cards::Keywords }

  before do
    unless Magic::Cards.const_defined?(:ParsedFormTaker)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:taker) { ResolvePermanent("Parsed Form Taker", owner: p1) }

  before { taker }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "stays on the battlefield while the form is pending" do
    game.settle!

    expect(game.battlefield.creatures).to include(taker)
  end

  it "can become a 3/3 flier" do
    game.resolve_choice!(form: :flying_3_3)

    expect([taker.power, taker.toughness]).to eq([3, 3])
    expect(taker.has_keyword?(keywords::FLYING)).to be(true)
    expect(taker.has_keyword?(keywords::VIGILANCE)).to be(false)
  end

  it "can become a 2/5 with vigilance" do
    game.resolve_choice!(form: :vigilance_2_5)

    expect([taker.power, taker.toughness]).to eq([2, 5])
    expect(taker.has_keyword?(keywords::VIGILANCE)).to be(true)
  end

  it "can become a 0/12 with defender" do
    game.resolve_choice!(form: :defender_0_12)

    expect([taker.power, taker.toughness]).to eq([0, 12])
    expect(taker.has_keyword?(keywords::DEFENDER)).to be(true)
  end

  it "takes the first form when the choice is skipped" do
    game.skip_choice!
    game.settle!

    expect(taker.power).to eq(3)
    expect(taker.has_keyword?(keywords::FLYING)).to be(true)
  end

  it "rejects an unknown form" do
    expect { game.resolve_choice!(form: :bogus) }.to raise_error(ArgumentError)
  end
end
