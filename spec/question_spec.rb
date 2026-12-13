# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Question do
  describe Magic::Questions::PickOne do
    subject(:question) { described_class.new(id: :target, options: %i[a b]) }

    it { expect(question.kind).to eq(:pick_one) }
    it { expect(question.invalid_reason(:a)).to be_nil }
    it { expect(question.invalid_reason(:c)).to match(/not one of the options/) }
  end

  describe Magic::Questions::PickMany do
    subject(:question) { described_class.new(id: :modes, options: %i[a b c], min: 1, max: 2) }

    it { expect(question.kind).to eq(:pick_many) }
    it { expect(question.invalid_reason(%i[a b])).to be_nil }
    it { expect(question.invalid_reason(:a)).to match(/expected an Array/) }
    it { expect(question.invalid_reason([])).to match(/expected 1 to 2 options, got 0/) }
    it { expect(question.invalid_reason(%i[a d])).to match(/:d\] is not among the options/) }
    it { expect(question.invalid_reason(%i[a a])).to match(/must be different/) }

    it "allows repeats when not distinct" do
      repeating = described_class.new(id: :modes, options: %i[a b], min: 2, distinct: false)
      expect(repeating.invalid_reason(%i[a a])).to be_nil
    end
  end

  describe Magic::Questions::Number do
    subject(:question) { described_class.new(id: :x, min: 0, max: 3) }

    it { expect(question.invalid_reason(3)).to be_nil }
    it { expect(question.invalid_reason(4)).to match(/at most 3/) }
    it { expect(question.invalid_reason(-1)).to match(/at least 0/) }
    it { expect(question.invalid_reason("2")).to match(/expected an Integer/) }
  end

  describe Magic::Questions::Distribute do
    subject(:question) { described_class.new(id: :damage, options: %i[a b], total: 3) }

    it { expect(question.invalid_reason({ a: 2, b: 1 })).to be_nil }
    it { expect(question.invalid_reason({ a: 2 })).to match(/add up to 3, got 2/) }
    it { expect(question.invalid_reason({ a: 3, b: 0 })).to match(/at least 1/) }
    it { expect(question.invalid_reason({ c: 3 })).to match(/not among the options/) }
  end

  describe Magic::Questions::ManaPayment do
    subject(:question) { described_class.new(id: :mana, cost: { generic: 1, green: 1 }) }

    it { expect(question.cost).to eq(generic: 1, green: 1) }
    it { expect(question.invalid_reason(:auto)).to be_nil }
    it { expect(question.invalid_reason({ green: 2 })).to be_nil }
    it { expect(question.invalid_reason(:later)).to match(/expected :auto or a payment Hash/) }
  end

  describe Magic::Questions::YesNo do
    subject(:question) { described_class.new(id: :kicker) }

    it { expect(question.invalid_reason(false)).to be_nil }
    it { expect(question.invalid_reason(nil)).to match(/true or false/) }
  end

  describe Magic::Questions::Order do
    subject(:question) { described_class.new(id: :top, options: %i[a b c]) }

    it { expect(question.invalid_reason(%i[c a b])).to be_nil }
    it { expect(question.invalid_reason(%i[a b])).to match(/every option exactly once/) }
    it { expect(question.invalid_reason(%i[a a b])).to match(/every option exactly once/) }
  end

  describe Magic::Questions::Assign do
    subject(:question) { described_class.new(id: :blocks, options: %i[a b], choices: %i[x y], max_each: 2) }

    it { expect(question.kind).to eq(:assign) }
    it { expect(question.invalid_reason({})).to be_nil }
    it { expect(question.invalid_reason({ a: :x, b: %i[x y] })).to be_nil }
    it { expect(question.invalid_reason([[:a, :x]])).to match(/expected a Hash/) }
    it { expect(question.invalid_reason({ c: :x })).to match(/not among the options/) }
    it { expect(question.invalid_reason({ a: :z })).to match(/not among the choices/) }
    it { expect(question.invalid_reason({ a: %i[x x] })).to match(/same choice twice/) }
    it { expect(described_class.new(id: :blocks, options: %i[a], choices: %i[x y]).invalid_reason({ a: %i[x y] })).to match(/at most 1/) }
    it { expect(described_class.pairs({ a: :x, b: %i[x y] })).to eq([%i[a x], %i[b x], %i[b y]]) }
  end

  it "survives a Marshal round trip" do
    question = Magic::Questions::PickMany.new(id: [:mode_target, 0], prompt: "Pick", options: %i[a b], min: 1)
    copy = Marshal.load(Marshal.dump(question))

    expect([copy.id, copy.prompt, copy.options, copy.min, copy.max]).to eq([[:mode_target, 0], "Pick", %i[a b], 1, 1])
  end
end
